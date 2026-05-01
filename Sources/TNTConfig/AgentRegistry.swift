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
        let path = environment["PATH"] ?? ""
        for dir in path.split(separator: ":") {
            let candidate = (String(dir) as NSString).appendingPathComponent(command)
            if isExecutable(path: candidate, fileManager: fileManager) {
                return candidate
            }
        }
        return nil
    }

    private func isExecutable(path: String, fileManager: FileManager) -> Bool {
        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: path, isDirectory: &isDir), !isDir.boolValue else { return false }
        return fileManager.isExecutableFile(atPath: path)
    }
}

