import Foundation
import Darwin

private func acpDebugLog(_ message: @autoclosure () -> String) {
    guard ProcessInfo.processInfo.environment["TNT_ACP_DEBUG"] == "1" else { return }
    FileHandle.standardError.write(Data("[tnt-acp] \(message())\n".utf8))
}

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

    private var process: Process?
    private var stdinWrite: FileHandle?
    private var stdoutRead: FileHandle?
    private var stderrRead: FileHandle?

    private let ioQueue = DispatchQueue(label: "tnt.acp.transport.io", qos: .userInitiated)
    private var isStarted = false

    public init() {}

    deinit {
        kill()
    }

    public func start(_ config: Configuration) throws {
        guard !isStarted else { throw TransportError.alreadyRunning }
        acpDebugLog("transport start command=\(config.command) args=\(config.args) cwd=\(config.currentDirectoryPath ?? "")")

        let process = Process()
        let stdinPipe = Pipe()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()

        process.executableURL = URL(fileURLWithPath: config.command)
        process.arguments = config.args
        process.environment = config.environment
        if let cwd = config.currentDirectoryPath, !cwd.isEmpty {
            process.currentDirectoryURL = URL(fileURLWithPath: cwd, isDirectory: true)
        }
        process.standardInput = stdinPipe
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        do {
            try process.run()
        } catch {
            acpDebugLog("transport start failed error=\(error)")
            throw TransportError.failedToStart(String(describing: error))
        }

        let pid = process.processIdentifier
        if setpgid(pid, pid) == 0 {
            acpDebugLog("transport process group pid=\(pid)")
        } else {
            acpDebugLog("transport setpgid skipped pid=\(pid) errno=\(errno)")
        }
        acpDebugLog("transport started pid=\(pid)")
        self.process = process
        stdinWrite = stdinPipe.fileHandleForWriting
        stdoutRead = stdoutPipe.fileHandleForReading
        stderrRead = stderrPipe.fileHandleForReading
        isStarted = true
    }

    public func kill() {
        guard isStarted || process != nil else { return }
        let processToKill = process
        if let processToKill, processToKill.isRunning {
            let pid = processToKill.processIdentifier
            acpDebugLog("transport terminate pid=\(pid)")
            Self.signalProcessGroupOrProcess(pid: pid, signal: SIGTERM)
            ioQueue.asyncAfter(deadline: .now() + 0.4) { [processToKill] in
                let pid = processToKill.processIdentifier
                if processToKill.isRunning {
                    acpDebugLog("transport kill pid=\(pid)")
                    Self.signalProcessGroupOrProcess(pid: pid, signal: SIGKILL)
                }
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
        process = nil
        isStarted = false
    }

    private static func signalProcessGroupOrProcess(pid: pid_t, signal: Int32) {
        if Darwin.kill(-pid, signal) == 0 {
            return
        }
        _ = Darwin.kill(pid, signal)
    }

    public func write(_ data: Data) throws {
        guard isStarted else { throw TransportError.notRunning }
        guard !data.isEmpty else { return }
        guard let stdinWrite else { throw TransportError.notRunning }
        acpDebugLog("transport write bytes=\(data.count) text=\(String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "<non-utf8>")")
        try stdinWrite.write(contentsOf: data)
    }

    public func stdoutBytes() -> AsyncStream<Data> {
        guard let stdoutRead else { return AsyncStream { $0.finish() } }
        return bytesStream(from: stdoutRead, name: "stdout")
    }

    public func stderrBytes() -> AsyncStream<Data> {
        guard let stderrRead else { return AsyncStream { $0.finish() } }
        return bytesStream(from: stderrRead, name: "stderr")
    }

    private func bytesStream(from handle: FileHandle, name: String) -> AsyncStream<Data> {
        AsyncStream { continuation in
            acpDebugLog("\(name) reader start")
            handle.readabilityHandler = { h in
                let data = h.availableData
                guard !data.isEmpty else {
                    acpDebugLog("\(name) reader eof")
                    h.readabilityHandler = nil
                    continuation.finish()
                    return
                }
                acpDebugLog("\(name) read bytes=\(data.count) text=\(String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "<non-utf8>")")
                continuation.yield(data)
            }
            continuation.onTermination = { _ in
                acpDebugLog("\(name) stream terminated")
                handle.readabilityHandler = nil
            }
        }
    }
}
