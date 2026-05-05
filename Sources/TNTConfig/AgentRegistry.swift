import Foundation

public struct AgentAvailability: Sendable, Equatable {
    public var agent: TNTConfig.Agent
    public var isAvailable: Bool
    public var resolvedPath: String?
    public var diagnostic: String?

    public init(agent: TNTConfig.Agent, isAvailable: Bool, resolvedPath: String?, diagnostic: String?) {
        self.agent = agent
        self.isAvailable = isAvailable
        self.resolvedPath = resolvedPath
        self.diagnostic = diagnostic
    }
}

public struct AgentRegistry: Sendable, Equatable {
    public var agents: [TNTConfig.Agent]

    public init(agents: [TNTConfig.Agent]) {
        self.agents = agents
    }

    public func availability(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        fileManager: FileManager = .default
    ) -> [AgentAvailability] {
        agents.map { agent in
            let resolved = resolveExecutablePath(command: agent.command, environment: environment, fileManager: fileManager)
            if let resolved {
                return AgentAvailability(agent: agent, isAvailable: true, resolvedPath: resolved, diagnostic: nil)
            }
            return AgentAvailability(
                agent: agent,
                isAvailable: false,
                resolvedPath: nil,
                diagnostic: "Command not found on PATH: \(agent.command)"
            )
        }
    }

    private func resolveExecutablePath(
        command: String,
        environment: [String: String],
        fileManager: FileManager
    ) -> String? {
        if command.contains("/") {
            return isExecutable(path: command, fileManager: fileManager) ? command : nil
        }
        for dir in executableSearchDirectories(environment: environment) {
            let candidate = (dir as NSString).appendingPathComponent(command)
            if isExecutable(path: candidate, fileManager: fileManager) {
                return candidate
            }
        }
        return nil
    }

    private func executableSearchDirectories(environment: [String: String]) -> [String] {
        var seen = Set<String>()
        var dirs: [String] = []

        func append(_ path: String) {
            guard !path.isEmpty, !seen.contains(path) else { return }
            seen.insert(path)
            dirs.append(path)
        }

        projectLocalSearchRoots(environment: environment).forEach { root in
            append((root as NSString).appendingPathComponent("Vendor/codex-acp/darwin-arm64"))
            append((root as NSString).appendingPathComponent("node_modules/.bin"))
        }

        if let resourcePath = Bundle.main.resourcePath {
            append((resourcePath as NSString).appendingPathComponent("codex-acp/darwin-arm64"))
            append((resourcePath as NSString).appendingPathComponent("Vendor/codex-acp/darwin-arm64"))
        }

        for dir in ACPAgentInstaller().installedSearchDirectories() {
            append(dir)
        }

        for dir in (environment["PATH"] ?? "").split(separator: ":") {
            append(String(dir))
        }

        let home = NSHomeDirectory()
        [
            "\(home)/n/bin",
            "\(home)/.npm-global/bin",
            "\(home)/.local/bin",
            "/opt/homebrew/bin",
            "/usr/local/bin",
            "/usr/bin",
            "/bin"
        ].forEach(append)

        return dirs
    }

    private func projectLocalSearchRoots(environment: [String: String]) -> [String] {
        var roots: [String] = []
        func append(_ path: String?) {
            guard let path, !path.isEmpty, !roots.contains(path) else { return }
            roots.append(path)
        }

        append(environment["PWD"])
        append(FileManager.default.currentDirectoryPath)

        if let executablePath = Bundle.main.executablePath {
            var url = URL(fileURLWithPath: executablePath)
            for _ in 0..<6 {
                url.deleteLastPathComponent()
                append(url.path)
            }
        }

        return roots
    }

    private func isExecutable(path: String, fileManager: FileManager) -> Bool {
        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: path, isDirectory: &isDir), !isDir.boolValue else { return false }
        return fileManager.isExecutableFile(atPath: path)
    }
}
