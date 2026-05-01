import Foundation
import Darwin

public final class PTYController {
    @_silgen_name("fork")
    private func tnt_fork() -> pid_t

    @_silgen_name("setsid")
    private func tnt_setsid() -> pid_t

    @_silgen_name("execve")
    private func tnt_execve(
        _ path: UnsafePointer<CChar>,
        _ argv: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>,
        _ envp: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>
    ) -> Int32

    public enum PTYError: Error, CustomStringConvertible {
        case alreadySpawned
        case openPTYFailed(errno: Int32)
        case forkFailed(errno: Int32)
        case invalidArguments

        public var description: String {
            switch self {
            case .alreadySpawned:
                return "PTY is already spawned"
            case .openPTYFailed(let e):
                return "openpty failed (errno=\(e))"
            case .forkFailed(let e):
                return "fork failed (errno=\(e))"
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

        let pid = tnt_fork()
        if pid < 0 {
            let e = errno
            close(master)
            close(slave)
            throw PTYError.forkFailed(errno: e)
        }

        if pid == 0 {
            // Child
            _ = tnt_setsid()

            // Ensure the slave is the controlling terminal.
            _ = ioctl(slave, TIOCSCTTY, 0)

            _ = dup2(slave, STDIN_FILENO)
            _ = dup2(slave, STDOUT_FILENO)
            _ = dup2(slave, STDERR_FILENO)

            close(master)
            if slave > STDERR_FILENO {
                close(slave)
            }

            if let cwdCString {
                _ = chdir(cwdCString)
            }

            if let shellCString {
                _ = tnt_execve(shellCString, argv, envp)
            }

            // If execve returns, it failed.
            _exit(127)
        }

        // Parent
        close(slave)

        masterFD = master
        slaveFD = -1
        childPID = pid

        // Non-blocking reads.
        let flags = fcntl(masterFD, F_GETFL)
        _ = fcntl(masterFD, F_SETFL, flags | O_NONBLOCK)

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
