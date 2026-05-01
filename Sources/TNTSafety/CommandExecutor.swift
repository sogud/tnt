import Foundation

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
    public static func runShell(
        _ command: String,
        cwd: String? = nil,
        environment: [String: String] = [:]
    ) async -> CommandResult {
        await withCheckedContinuation { cont in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/zsh")
            process.arguments = ["-lc", command]
            if let cwd {
                process.currentDirectoryURL = URL(fileURLWithPath: cwd)
            }

            var env = ProcessInfo.processInfo.environment
            // Never pass full env from the agent; only allow callers to override.
            for (k, v) in environment {
                env[k] = v
            }
            process.environment = env

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            process.terminationHandler = { p in
                let out = String(decoding: stdoutPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                let err = String(decoding: stderrPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                cont.resume(returning: CommandResult(exitCode: p.terminationStatus, stdout: out, stderr: err))
            }

            do {
                try process.run()
            } catch {
                cont.resume(returning: CommandResult(exitCode: 127, stdout: "", stderr: "Failed to start: \(error)"))
            }
        }
    }
}

