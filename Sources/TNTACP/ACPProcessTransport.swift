import Foundation
import Darwin

public final class ACPProcessTransport: @unchecked Sendable {
    public struct Configuration: Sendable, Equatable {
        public var command: String
        public var args: [String]
        public var environment: [String: String]
        public var currentDirectoryPath: String?

        public init(command: String, args: [String] = [], environment: [String: String] = ProcessInfo.processInfo.environment, currentDirectoryPath: String? = nil) {
            self.command = command
            self.args = args
            self.environment = environment
            self.currentDirectoryPath = currentDirectoryPath
        }
    }

    public enum TransportError: Error, CustomStringConvertible, Sendable, Equatable {
        case alreadyRunning
        case notRunning
        case failedToStart(String)

        public var description: String {
            switch self {
            case .alreadyRunning: return "ACP transport already running"
            case .notRunning: return "ACP transport not running"
            case .failedToStart(let msg): return "ACP transport failed to start: \(msg)"
            }
        }
    }

    private var pid: pid_t = 0
    private var stdinWrite: FileHandle?
    private var stdoutRead: FileHandle?
    private var stderrRead: FileHandle?

    private let ioQueue = DispatchQueue(label: "tnt.acp.transport.io", qos: .userInitiated)
    private var isStarted = false

    public init() {}

    public func start(_ config: Configuration) throws {
        guard !isStarted else { throw TransportError.alreadyRunning }
        func makePipe() throws -> (read: Int32, write: Int32) {
            var fds = [Int32](repeating: 0, count: 2)
            let rc = fds.withUnsafeMutableBufferPointer { buf -> Int32 in
                guard let base = buf.baseAddress else { return -1 }
                return pipe(base)
            }
            guard rc == 0 else {
                throw TransportError.failedToStart("pipe() failed (errno=\(errno))")
            }
            return (read: fds[0], write: fds[1])
        }

        let stdinPipe = try makePipe()
        let stdoutPipe = try makePipe()
        let stderrPipe = try makePipe()

        let childStdin = stdinPipe.read
        let parentStdin = stdinPipe.write
        let parentStdout = stdoutPipe.read
        let childStdout = stdoutPipe.write
        let parentStderr = stderrPipe.read
        let childStderr = stderrPipe.write

        func closeAllPipes() {
            _ = close(childStdin)
            _ = close(parentStdin)
            _ = close(parentStdout)
            _ = close(childStdout)
            _ = close(parentStderr)
            _ = close(childStderr)
        }

        var fileActions: posix_spawn_file_actions_t? = nil
        posix_spawn_file_actions_init(&fileActions)
        defer { posix_spawn_file_actions_destroy(&fileActions) }

        if let cwd = config.currentDirectoryPath, !cwd.isEmpty {
            cwd.withCString { cstr in
                _ = posix_spawn_file_actions_addchdir_np(&fileActions, cstr)
            }
        }

        _ = posix_spawn_file_actions_adddup2(&fileActions, childStdin, STDIN_FILENO)
        _ = posix_spawn_file_actions_adddup2(&fileActions, childStdout, STDOUT_FILENO)
        _ = posix_spawn_file_actions_adddup2(&fileActions, childStderr, STDERR_FILENO)

        _ = posix_spawn_file_actions_addclose(&fileActions, parentStdin)
        _ = posix_spawn_file_actions_addclose(&fileActions, parentStdout)
        _ = posix_spawn_file_actions_addclose(&fileActions, parentStderr)
        _ = posix_spawn_file_actions_addclose(&fileActions, childStdin)
        _ = posix_spawn_file_actions_addclose(&fileActions, childStdout)
        _ = posix_spawn_file_actions_addclose(&fileActions, childStderr)

        func dupCString(_ s: String) -> UnsafeMutablePointer<CChar>? {
            s.withCString { strdup($0) }
        }

        let argvStorage = [config.command] + config.args
        let argvCount = argvStorage.count + 1
        let argv = UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>.allocate(capacity: argvCount)
        for i in 0..<argvStorage.count { argv[i] = dupCString(argvStorage[i]) }
        argv[argvStorage.count] = nil
        defer {
            for i in 0..<argvCount { if let p = argv[i] { free(p) } }
            argv.deallocate()
        }

        let envPairs = config.environment.map { "\($0.key)=\($0.value)" }
        let envCount = envPairs.count + 1
        let envp = UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>.allocate(capacity: envCount)
        for i in 0..<envPairs.count { envp[i] = dupCString(envPairs[i]) }
        envp[envPairs.count] = nil
        defer {
            for i in 0..<envCount { if let p = envp[i] { free(p) } }
            envp.deallocate()
        }

        var childPid: pid_t = 0
        let status: Int32 = config.command.withCString { cmd in
            posix_spawn(&childPid, cmd, &fileActions, nil, argv, envp)
        }
        guard status == 0 else {
            closeAllPipes()
            throw TransportError.failedToStart("posix_spawn failed (status=\(status))")
        }

        // Parent: close child ends, keep stdin write + stdout/stderr read.
        _ = close(childStdin)
        _ = close(childStdout)
        _ = close(childStderr)

        stdinWrite = FileHandle(fileDescriptor: parentStdin, closeOnDealloc: true)
        stdoutRead = FileHandle(fileDescriptor: parentStdout, closeOnDealloc: true)
        stderrRead = FileHandle(fileDescriptor: parentStderr, closeOnDealloc: true)

        pid = childPid
        isStarted = true
    }

    public func kill() {
        guard isStarted else { return }
        if pid > 0 {
            _ = Darwin.kill(pid, SIGTERM)
            ioQueue.asyncAfter(deadline: .now() + 0.4) { [pid] in
                _ = Darwin.kill(pid, SIGKILL)
            }
        }

        try? stdinWrite?.close()
        stdoutRead?.readabilityHandler = nil
        try? stdoutRead?.close()
        stderrRead?.readabilityHandler = nil
        try? stderrRead?.close()

        stdinWrite = nil
        stdoutRead = nil
        stderrRead = nil
        pid = 0
        isStarted = false
    }

    public func write(_ data: Data) throws {
        guard isStarted else { throw TransportError.notRunning }
        guard !data.isEmpty else { return }
        guard let stdinWrite else { throw TransportError.notRunning }
        try stdinWrite.write(contentsOf: data)
    }

    public func stdoutBytes() -> AsyncStream<Data> {
        guard let stdoutRead else { return AsyncStream { $0.finish() } }
        return bytesStream(from: stdoutRead)
    }

    public func stderrBytes() -> AsyncStream<Data> {
        guard let stderrRead else { return AsyncStream { $0.finish() } }
        return bytesStream(from: stderrRead)
    }

    private func bytesStream(from handle: FileHandle) -> AsyncStream<Data> {
        AsyncStream { continuation in
            let handlerQueue = ioQueue
            handle.readabilityHandler = { h in
                handlerQueue.async {
                    let data = h.availableData
                    if data.isEmpty {
                        continuation.finish()
                        h.readabilityHandler = nil
                        return
                    }
                    continuation.yield(data)
                }
            }
            continuation.onTermination = { _ in
                handle.readabilityHandler = nil
            }
        }
    }
}
