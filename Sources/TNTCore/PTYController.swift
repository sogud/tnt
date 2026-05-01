import Foundation
import Darwin

public final class PTYController {
    public enum PTYError: Error, CustomStringConvertible {
        case alreadySpawned
        case openPTYFailed(errno: Int32)
        case ptsnameFailed(errno: Int32)
        case posixSpawnFailed(status: Int32)
        case invalidArguments

        public var description: String {
            switch self {
            case .alreadySpawned:
                return "PTY is already spawned"
            case .openPTYFailed(let e):
                return "openpty failed (errno=\(e))"
            case .ptsnameFailed(let e):
                return "ptsname failed (errno=\(e))"
            case .posixSpawnFailed(let status):
                return "posix_spawn failed (status=\(status))"
            case .invalidArguments:
                return "invalid arguments for spawn"
            }
        }
    }

    public var onRead: (@Sendable (Data) -> Void)?

    private var masterFD: Int32 = -1
    private var slaveFD: Int32 = -1
    private var childPID: pid_t = 0

    private let readQueue = DispatchQueue(label: "tnt.pty.read", qos: .userInitiated)
    private var readSource: DispatchSourceRead?

    public init() {}

    public func spawn(shell: String, cwd: String?, env: [String: String]) throws {
        if masterFD != -1 || childPID != 0 {
            throw PTYError.alreadySpawned
        }

        let shellPath = shell
        guard !shellPath.isEmpty else { throw PTYError.invalidArguments }
        let shellName = (shellPath as NSString).lastPathComponent
        let argv0 = "-" + shellName

        func dupCString(_ s: String) -> UnsafeMutablePointer<CChar>? {
            s.withCString { strdup($0) }
        }

        let argvStorage = [argv0, "-l"]
        let argvCount = argvStorage.count + 1
        let argv = UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>.allocate(capacity: argvCount)
        for i in 0..<argvStorage.count {
            argv[i] = dupCString(argvStorage[i])
        }
        argv[argvStorage.count] = nil

        let envPairs = env.map { "\($0.key)=\($0.value)" }
        let envCount = envPairs.count + 1
        let envp = UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>.allocate(capacity: envCount)
        for i in 0..<envPairs.count {
            envp[i] = dupCString(envPairs[i])
        }
        envp[envPairs.count] = nil

        let cwdCString: UnsafeMutablePointer<CChar>? = cwd.flatMap(dupCString(_:))
        let shellCString: UnsafeMutablePointer<CChar>? = dupCString(shellPath)

        defer {
            for i in 0..<argvCount {
                if let p = argv[i] { free(p) }
            }
            argv.deallocate()

            for i in 0..<envCount {
                if let p = envp[i] { free(p) }
            }
            envp.deallocate()

            if let cwdCString { free(cwdCString) }
            if let shellCString { free(shellCString) }
        }

        var master: Int32 = -1
        var slave: Int32 = -1
        if openpty(&master, &slave, nil, nil, nil) != 0 {
            throw PTYError.openPTYFailed(errno: errno)
        }

        guard let slaveName = ptsname(master).map({ String(cString: $0) }) else {
            let e = errno
            close(master)
            close(slave)
            throw PTYError.ptsnameFailed(errno: e)
        }

        // We intentionally re-open the slave in the child after setsid() so it becomes
        // the controlling terminal for the spawned login shell.
        close(slave)

        var fileActions: posix_spawn_file_actions_t? = nil
        posix_spawn_file_actions_init(&fileActions)
        defer { posix_spawn_file_actions_destroy(&fileActions) }

        // Ensure the child doesn't inherit the master end.
        posix_spawn_file_actions_addclose(&fileActions, master)

        slaveName.withCString { slavePath in
            _ = posix_spawn_file_actions_addopen(&fileActions, STDIN_FILENO, slavePath, O_RDWR, 0)
            _ = posix_spawn_file_actions_addopen(&fileActions, STDOUT_FILENO, slavePath, O_WRONLY, 0)
            _ = posix_spawn_file_actions_addopen(&fileActions, STDERR_FILENO, slavePath, O_WRONLY, 0)
        }

        var spawnAttr: posix_spawnattr_t? = nil
        posix_spawnattr_init(&spawnAttr)
        defer { posix_spawnattr_destroy(&spawnAttr) }

        #if os(macOS)
        var spawnFlags: Int16 = 0
        spawnFlags |= Int16(POSIX_SPAWN_SETSID)
        posix_spawnattr_setflags(&spawnAttr, spawnFlags)
        #endif

        var pid: pid_t = 0
        let status: Int32 = shellPath.withCString { shellC in
            posix_spawn(&pid, shellC, &fileActions, &spawnAttr, argv, envp)
        }

        if status != 0 {
            close(master)
            throw PTYError.posixSpawnFailed(status: status)
        }

        masterFD = master
        slaveFD = -1
        childPID = pid

        // Non-blocking reads.
        let currentFlags = fcntl(masterFD, F_GETFL)
        _ = fcntl(masterFD, F_SETFL, currentFlags | O_NONBLOCK)

        startReading()
    }

    public func write(_ data: Data) {
        guard masterFD != -1, !data.isEmpty else { return }
        data.withUnsafeBytes { raw in
            guard var ptr = raw.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
            var remaining = raw.count
            while remaining > 0 {
                let written = Darwin.write(masterFD, ptr, remaining)
                if written > 0 {
                    remaining -= written
                    ptr = ptr.advanced(by: written)
                } else if written == -1, errno == EINTR {
                    continue
                } else {
                    break
                }
            }
        }
    }

    public func resize(cols: Int, rows: Int) {
        guard masterFD != -1, cols > 0, rows > 0 else { return }
        var ws = winsize(ws_row: UInt16(clamping: rows), ws_col: UInt16(clamping: cols), ws_xpixel: 0, ws_ypixel: 0)
        _ = ioctl(masterFD, TIOCSWINSZ, &ws)
        if childPID > 0 {
            _ = kill(childPID, SIGWINCH)
        }
    }

    public func terminate() {
        readSource?.cancel()
        readSource = nil

        if childPID > 0 {
            _ = kill(childPID, SIGTERM)

            var status: Int32 = 0
            let start = Date()
            while Date().timeIntervalSince(start) < 0.5 {
                let r = waitpid(childPID, &status, WNOHANG)
                if r == childPID {
                    break
                }
                usleep(10_000)
            }

            _ = kill(childPID, SIGKILL)
            _ = waitpid(childPID, &status, 0)
        }

        childPID = 0

        if masterFD != -1 {
            close(masterFD)
            masterFD = -1
        }
    }

    private func startReading() {
        guard masterFD != -1 else { return }
        let source = DispatchSource.makeReadSource(fileDescriptor: masterFD, queue: readQueue)
        source.setEventHandler { [weak self] in
            self?.drainReadable()
        }
        source.setCancelHandler { [weak self] in
            self?.readSource = nil
        }
        readSource = source
        source.resume()
    }

    private func drainReadable() {
        guard masterFD != -1 else { return }
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        while true {
            let n = Darwin.read(masterFD, &buffer, buffer.count)
            if n > 0 {
                onRead?(Data(buffer[0..<n]))
                continue
            }
            if n == 0 {
                // EOF
                terminate()
                return
            }
            if n == -1 {
                if errno == EAGAIN || errno == EWOULDBLOCK {
                    return
                }
                if errno == EINTR {
                    continue
                }
                return
            }
        }
    }
}
