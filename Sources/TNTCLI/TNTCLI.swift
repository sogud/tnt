import Foundation
import TNTConfig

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
        let result = TNTConfigLoader.load()
        for item in result.diagnostics.items {
            let line = "[\(item.severity.rawValue)] \(item.message)"
            (item.severity == .error ? stderr : stdout)(line)
        }

        guard let cfg = result.config else {
            stderr("Config is missing or invalid.")
            return 2
        }

        let registry = AgentRegistry(agents: cfg.agents)
        let availability = registry.availability()

        if availability.isEmpty {
            stderr("No agents configured in tnt.toml ([[agents]]).")
            return 3
        }

        var exit: Int32 = 0
        for a in availability {
            if a.isAvailable {
                stdout("agent \(a.agent.id): OK (\(a.resolvedPath ?? a.agent.command))")
            } else {
                stderr("agent \(a.agent.id): MISSING (\(a.agent.command))")
                if let diag = a.diagnostic { stderr("  \(diag)") }
                exit = 4
            }
        }
        return exit
    }
}
