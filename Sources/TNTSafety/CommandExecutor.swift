import Foundation
import Darwin

public struct CommandResult: Sendable, Equatable {
    public var exitCode: Int32
    public var stdout: String
    public var stderr: String

    public init(exitCode: Int32, stdout: String, stderr: String) {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }
}

public enum CommandExecutor {
    public static func run(
        executablePath: String,
        arguments: [String],
        cwd: String? = nil,
        environment: [String: String] = [:]
    ) async -> CommandResult {
        await withCheckedContinuation { cont in
            DispatchQueue.global(qos: .userInitiated).async {
                func dupCString(_ s: String) -> UnsafeMutablePointer<CChar>? {
                    s.withCString { strdup($0) }
                }

                func makePipe() -> (read: Int32, write: Int32)? {
                    var fds = [Int32](repeating: 0, count: 2)
                    let rc = fds.withUnsafeMutableBufferPointer { buf -> Int32 in
                        guard let base = buf.baseAddress else { return -1 }
                        return pipe(base)
                    }
                    guard rc == 0 else { return nil }
                    return (read: fds[0], write: fds[1])
                }

                guard let outPipe = makePipe(), let errPipe = makePipe() else {
                    cont.resume(returning: CommandResult(exitCode: 127, stdout: "", stderr: "pipe() failed (errno=\(errno))"))
                    return
                }

                var fileActions: posix_spawn_file_actions_t? = nil
                posix_spawn_file_actions_init(&fileActions)
                defer { posix_spawn_file_actions_destroy(&fileActions) }

                if let cwd, !cwd.isEmpty {
                    cwd.withCString { cstr in
                        _ = posix_spawn_file_actions_addchdir_np(&fileActions, cstr)
                    }
                }

                _ = posix_spawn_file_actions_addopen(&fileActions, STDIN_FILENO, "/dev/null", O_RDONLY, 0)
                _ = posix_spawn_file_actions_adddup2(&fileActions, outPipe.write, STDOUT_FILENO)
                _ = posix_spawn_file_actions_adddup2(&fileActions, errPipe.write, STDERR_FILENO)
                _ = posix_spawn_file_actions_addclose(&fileActions, outPipe.read)
                _ = posix_spawn_file_actions_addclose(&fileActions, errPipe.read)
                _ = posix_spawn_file_actions_addclose(&fileActions, outPipe.write)
                _ = posix_spawn_file_actions_addclose(&fileActions, errPipe.write)

                let argvStorage = [executablePath] + arguments
                let argvCount = argvStorage.count + 1
                let argv = UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>.allocate(capacity: argvCount)
                for i in 0..<argvStorage.count { argv[i] = dupCString(argvStorage[i]) }
                argv[argvStorage.count] = nil
                defer {
                    for i in 0..<argvCount { if let p = argv[i] { free(p) } }
                    argv.deallocate()
                }

                var env = ProcessInfo.processInfo.environment
                for (k, v) in environment { env[k] = v }
                let envPairs = env.map { "\($0.key)=\($0.value)" }
                let envCount = envPairs.count + 1
                let envp = UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>.allocate(capacity: envCount)
                for i in 0..<envPairs.count { envp[i] = dupCString(envPairs[i]) }
                envp[envPairs.count] = nil
                defer {
                    for i in 0..<envCount { if let p = envp[i] { free(p) } }
                    envp.deallocate()
                }

                var pid: pid_t = 0
                let spawnStatus: Int32 = executablePath.withCString { exe in
                    posix_spawn(&pid, exe, &fileActions, nil, argv, envp)
                }
                guard spawnStatus == 0 else {
                    _ = close(outPipe.read)
                    _ = close(outPipe.write)
                    _ = close(errPipe.read)
                    _ = close(errPipe.write)
                    cont.resume(returning: CommandResult(exitCode: 127, stdout: "", stderr: "posix_spawn failed (status=\(spawnStatus))"))
                    return
                }

                // Parent: close write ends, read from read ends.
                _ = close(outPipe.write)
                _ = close(errPipe.write)

                let outHandle = FileHandle(fileDescriptor: outPipe.read, closeOnDealloc: true)
                let errHandle = FileHandle(fileDescriptor: errPipe.read, closeOnDealloc: true)

                let group = DispatchGroup()
                var outData = Data()
                var errData = Data()

                group.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    outData = outHandle.readDataToEndOfFile()
                    group.leave()
                }

                group.enter()
                DispatchQueue.global(qos: .userInitiated).async {
                    errData = errHandle.readDataToEndOfFile()
                    group.leave()
                }

                var status: Int32 = 0
                _ = waitpid(pid, &status, 0)
                group.wait()

                // Swift doesn't import C macros; implement locally
                let exitCode: Int32
                let wstatus = status & 0x7F
                if wstatus == 0 {
                    // WIFEXITED: normal exit
                    exitCode = Int32((status >> 8) & 0xFF)
                } else if wstatus != 0x7F {
                    // WIFSIGNALED: killed by signal
                    exitCode = 128 + Int32(wstatus)
                } else {
                    exitCode = 1
                }

                let out = String(decoding: outData, as: UTF8.self)
                let err = String(decoding: errData, as: UTF8.self)
                cont.resume(returning: CommandResult(exitCode: exitCode, stdout: out, stderr: err))
            }
        }
    }

    public static func runShell(
        _ command: String,
        cwd: String? = nil,
        environment: [String: String] = [:]
    ) async -> CommandResult {
        await run(executablePath: "/bin/zsh", arguments: ["-lc", command], cwd: cwd, environment: environment)
    }
}
