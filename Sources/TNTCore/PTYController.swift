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

    private let stateLock = NSLock()
    private var isTerminating = false
    private var lastResizeCols: Int = 0
    private var lastResizeRows: Int = 0
    private var resizeEventCountStorage: Int = 0

    private let readQueue = DispatchQueue(label: "tnt.pty.read", qos: .userInitiated)
    private var readSource: DispatchSourceRead?

    public init() {}

    public static func normalizedEnvironment(_ env: [String: String]) -> [String: String] {
        var normalized = env
        let term = normalized["TERM"]?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if term == nil || term == "" || term == "dumb" {
            normalized["TERM"] = "xterm-256color"
        }
        if normalized["COLORTERM"]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true {
            normalized["COLORTERM"] = "truecolor"
        }
        if normalized["TERM_PROGRAM"]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true {
            normalized["TERM_PROGRAM"] = "TNT"
        }
        if normalized["PROMPT_EOL_MARK"]?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true {
            normalized["PROMPT_EOL_MARK"] = ""
        }
        let localeValues = [
            normalized["LC_ALL"],
            normalized["LC_CTYPE"],
            normalized["LANG"]
        ].compactMap { $0?.lowercased() }
        let hasUTF8Locale = localeValues.contains { value in
            value.contains("utf-8") || value.contains("utf8")
        }
        if !hasUTF8Locale {
            normalized["LC_CTYPE"] = "UTF-8"
        }
        return normalized
    }

    var isRunningForTesting: Bool {
        withStateLock {
            masterFD != -1 && childPID > 0
        }
    }

    var resizeEventCountForTesting: Int {
        withStateLock { resizeEventCountStorage }
    }

    public func spawn(
        shell: String,
        cwd: String?,
        env: [String: String],
        initialCols: Int? = nil,
        initialRows: Int? = nil
    ) throws {
        if withStateLock({ masterFD != -1 || childPID != 0 || isTerminating }) {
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

        let envPairs = Self.normalizedEnvironment(env).map { "\($0.key)=\($0.value)" }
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

        var initialWinsize: winsize?
        if let initialCols, let initialRows, initialCols > 0, initialRows > 0 {
            initialWinsize = winsize(
                ws_row: UInt16(clamping: initialRows),
                ws_col: UInt16(clamping: initialCols),
                ws_xpixel: 0,
                ws_ypixel: 0
            )
        }

        var master: Int32 = -1
        var slave: Int32 = -1
        let openResult: Int32
        if var initialWinsize {
            openResult = openpty(&master, &slave, nil, nil, &initialWinsize)
        } else {
            openResult = openpty(&master, &slave, nil, nil, nil)
        }
        if openResult != 0 {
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
        if let cwdCString {
            let chdirStatus: Int32
            if #available(macOS 26.0, *) {
                chdirStatus = posix_spawn_file_actions_addchdir(&fileActions, cwdCString)
            } else {
                chdirStatus = posix_spawn_file_actions_addchdir_np(&fileActions, cwdCString)
            }
            if chdirStatus != 0 {
                close(master)
                throw PTYError.posixSpawnFailed(status: chdirStatus)
            }
        }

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

        if let initialCols, let initialRows, initialCols > 0, initialRows > 0 {
            var ws = winsize(
                ws_row: UInt16(clamping: initialRows),
                ws_col: UInt16(clamping: initialCols),
                ws_xpixel: 0,
                ws_ypixel: 0
            )
            _ = ioctl(master, TIOCSWINSZ, &ws)
            _ = kill(pid, SIGWINCH)
        }

        withStateLock {
            masterFD = master
            slaveFD = -1
            childPID = pid
            lastResizeCols = initialCols ?? 0
            lastResizeRows = initialRows ?? 0
        }

        // Non-blocking reads.
        let currentFlags = fcntl(master, F_GETFL)
        _ = fcntl(master, F_SETFL, currentFlags | O_NONBLOCK)

        startReading()
    }

    public func write(_ data: Data) {
        let fd = withStateLock { masterFD }
        guard fd != -1, !data.isEmpty else { return }
        data.withUnsafeBytes { raw in
            guard var ptr = raw.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
            var remaining = raw.count
            while remaining > 0 {
                let written = Darwin.write(fd, ptr, remaining)
                if written > 0 {
                    remaining -= written
                    ptr = ptr.advanced(by: written)
                } else if written == -1, errno == EINTR {
                    continue
                } else if written == -1, errno == EAGAIN || errno == EWOULDBLOCK {
                    break
                } else {
                    break
                }
            }
        }
    }

    public func resize(cols: Int, rows: Int) {
        guard cols > 0, rows > 0 else { return }
        let state = withStateLock { () -> (fd: Int32, pid: pid_t, shouldResize: Bool) in
            guard masterFD != -1 else { return (-1, 0, false) }
            guard cols != lastResizeCols || rows != lastResizeRows else {
                return (masterFD, childPID, false)
            }
            lastResizeCols = cols
            lastResizeRows = rows
            resizeEventCountStorage += 1
            return (masterFD, childPID, true)
        }
        guard state.shouldResize, state.fd != -1 else { return }
        var ws = winsize(ws_row: UInt16(clamping: rows), ws_col: UInt16(clamping: cols), ws_xpixel: 0, ws_ypixel: 0)
        _ = ioctl(state.fd, TIOCSWINSZ, &ws)
        if state.pid > 0 {
            _ = kill(state.pid, SIGWINCH)
        }
    }

    public func terminate() {
        closeSession(sendSignal: true)
    }

    private func startReading() {
        let fd = withStateLock { masterFD }
        guard fd != -1 else { return }
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: readQueue)
        source.setEventHandler { [weak self] in
            self?.drainReadable(fileDescriptor: fd)
        }
        source.setCancelHandler { [weak self] in
            guard let self else { return }
            self.withStateLock {
                self.readSource = nil
            }
        }
        withStateLock {
            readSource = source
        }
        source.resume()
    }

    private func drainReadable(fileDescriptor fd: Int32) {
        guard withStateLock({ masterFD == fd }) else { return }
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        while true {
            let n = Darwin.read(fd, &buffer, buffer.count)
            if n > 0 {
                onRead?(Data(buffer[0..<n]))
                continue
            }
            if n == 0 {
                closeSession(sendSignal: false)
                return
            }
            if n == -1 {
                if errno == EAGAIN || errno == EWOULDBLOCK {
                    return
                }
                if errno == EINTR {
                    continue
                }
                if errno == EBADF {
                    closeSession(sendSignal: false)
                }
                return
            }
        }
    }

    private func closeSession(sendSignal: Bool) {
        let cleanup = withStateLock { () -> (source: DispatchSourceRead?, fd: Int32, pid: pid_t)? in
            if isTerminating {
                return nil
            }
            if masterFD == -1, childPID == 0, readSource == nil {
                return nil
            }

            isTerminating = true
            let source = readSource
            let fd = masterFD
            let pid = childPID

            readSource = nil
            masterFD = -1
            slaveFD = -1
            childPID = 0
            lastResizeCols = 0
            lastResizeRows = 0

            return (source, fd, pid)
        }

        guard let cleanup else { return }

        cleanup.source?.cancel()

        if cleanup.fd != -1 {
            close(cleanup.fd)
        }

        if cleanup.pid > 0 {
            reapChild(pid: cleanup.pid, sendSignal: sendSignal)
        }

        withStateLock {
            isTerminating = false
        }
    }

    private func reapChild(pid: pid_t, sendSignal: Bool) {
        var status: Int32 = 0

        if sendSignal {
            _ = kill(pid, SIGTERM)
        }

        let start = Date()
        while Date().timeIntervalSince(start) < 0.5 {
            let r = waitpid(pid, &status, WNOHANG)
            if r == pid || (r == -1 && errno == ECHILD) {
                return
            }
            usleep(10_000)
        }

        _ = kill(pid, SIGKILL)
        while true {
            let r = waitpid(pid, &status, 0)
            if r == pid || (r == -1 && errno == ECHILD) {
                return
            }
            if r == -1 && errno == EINTR {
                continue
            }
            return
        }
    }

    @discardableResult
    private func withStateLock<T>(_ body: () -> T) -> T {
        stateLock.lock()
        defer { stateLock.unlock() }
        return body()
    }
}
