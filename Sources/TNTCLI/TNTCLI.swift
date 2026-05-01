import Foundation
import TNTConfig
import TNTSafety

public enum TNTCLI {
    public static func run(
        arguments: [String],
        stdout: (String) -> Void = { print($0) },
        stderr: (String) -> Void = { msg in
            let line = msg.hasSuffix("\n") ? msg : (msg + "\n")
            if let data = line.data(using: .utf8) {
                try? FileHandle.standardError.write(contentsOf: data)
            }
        }
    ) -> Int32 {
        let args = Array(arguments.dropFirst())
        guard let sub = args.first else {
            stderr(usage())
            return 1
        }

        switch sub {
        case "doctor":
            return doctor(args: Array(args.dropFirst()), stdout: stdout, stderr: stderr)
        default:
            stderr("Unknown command: \(sub)\n" + usage())
            return 1
        }
    }

    private static func usage() -> String {
        "usage: tnt doctor"
    }

    private static func doctor(args: [String], stdout: (String) -> Void, stderr: (String) -> Void) -> Int32 {
        var hasErrors = false

        let ghosttyPath = defaultGhosttyConfigPath()
        if FileManager.default.fileExists(atPath: ghosttyPath) {
            stdout("config.ghostty: OK (\(ghosttyPath))")
        } else {
            stderr("config.ghostty: MISSING (\(ghosttyPath))")
            hasErrors = true
        }

        let result = TNTConfigLoader.load()
        if let cfg = result.config {
            stdout("tnt.toml: OK")
            for item in result.diagnostics.items {
                let line = "[\(item.severity.rawValue)] \(item.message)"
                (item.severity == .error ? stderr : stdout)(line)
                if item.severity == .error { hasErrors = true }
            }

            let policy = SafetyPolicy.fromConfig(cfg.safety)
            stdout("safety:")
            stdout("  confirm_run_command = \(policy.confirmRunCommand)")
            stdout("  confirm_file_edit  = \(policy.confirmFileEdit)")
            stdout("  confirm_high_risk  = \(policy.confirmHighRisk)")

            let registry = AgentRegistry(agents: cfg.agents)
            let availability = registry.availability()

            if availability.isEmpty {
                stderr("agents: NONE (configure [[agents]] in tnt.toml)")
                hasErrors = true
            } else {
                stdout("agents:")
                for a in availability {
                    if a.isAvailable {
                        stdout("  [OK] \(a.agent.id) (\(a.agent.name)): \(a.resolvedPath ?? a.agent.command)")
                    } else {
                        stderr("  [MISSING] \(a.agent.id) (\(a.agent.name)): \(a.agent.command)")
                        if let diag = a.diagnostic { stderr("    \(diag)") }
                        hasErrors = true
                    }
                }
            }
        } else {
            let defaultPath = TNTConfigLoader.defaultConfigPath()
            stderr("tnt.toml: MISSING OR INVALID (\(defaultPath))")
            for item in result.diagnostics.items {
                let line = "[\(item.severity.rawValue)] \(item.message)"
                (item.severity == .error ? stderr : stdout)(line)
            }
            let policy = SafetyPolicy.safeDefaults()
            stdout("safety:")
            stdout("  confirm_run_command = \(policy.confirmRunCommand)")
            stdout("  confirm_file_edit  = \(policy.confirmFileEdit)")
            stdout("  confirm_high_risk  = \(policy.confirmHighRisk)")
            hasErrors = true
        }

        return hasErrors ? 1 : 0
    }
}

private func defaultGhosttyConfigPath(fileManager: FileManager = .default) -> String {
    let home = fileManager.homeDirectoryForCurrentUser.path
    return (home as NSString).appendingPathComponent(".config/tnt/config.ghostty")
}
