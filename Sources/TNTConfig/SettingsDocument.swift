import Foundation

public struct SettingsDocument: Sendable, Equatable {
    public struct Paths: Sendable, Equatable {
        public var configDirectory: String
        public var tntPath: String
        public var ghosttyPath: String

        public init(configDirectory: String, tntPath: String, ghosttyPath: String) {
            self.configDirectory = configDirectory
            self.tntPath = tntPath
            self.ghosttyPath = ghosttyPath
        }
    }

    public enum SaveError: Error, CustomStringConvertible, Sendable, Equatable {
        case invalidTOML(String)
        case validation(String)
        case writeFailed(String)

        public var description: String {
            switch self {
            case .invalidTOML(let message): return "Invalid TOML: \(message)"
            case .validation(let message): return "Config validation error: \(message)"
            case .writeFailed(let message): return "Write failed: \(message)"
            }
        }
    }

    public var paths: Paths
    public var tntText: String
    public var ghosttyText: String
    public var savedTntText: String
    public var savedGhosttyText: String
    public var tntExists: Bool
    public var ghosttyExists: Bool
    public var diagnostics: [String]

    public init(paths: Paths, fileManager: FileManager = .default) {
        self.paths = paths
        self.tntText = Self.defaultTNTConfigText
        self.ghosttyText = Self.defaultGhosttyConfigText
        self.savedTntText = Self.defaultTNTConfigText
        self.savedGhosttyText = Self.defaultGhosttyConfigText
        self.tntExists = false
        self.ghosttyExists = false
        self.diagnostics = []
        reload(fileManager: fileManager)
    }

    public init(configDirectory: String? = nil, fileManager: FileManager = .default) {
        let home = fileManager.homeDirectoryForCurrentUser.path
        let dir = configDirectory ?? (home as NSString).appendingPathComponent(".config/tnt")
        self.init(paths: Paths(
            configDirectory: dir,
            tntPath: (dir as NSString).appendingPathComponent("tnt.toml"),
            ghosttyPath: (dir as NSString).appendingPathComponent("config.ghostty")
        ), fileManager: fileManager)
    }

    public var isDirty: Bool {
        tntText != savedTntText || ghosttyText != savedGhosttyText
    }

    public var statusText: String {
        if diagnostics.contains(where: { $0.lowercased().contains("error") || $0.lowercased().contains("invalid") }) {
            return "Invalid TOML"
        }
        return isDirty ? "Unsaved" : "Saved"
    }

    public mutating func reload(fileManager: FileManager = .default) {
        diagnostics = []
        tntExists = fileManager.fileExists(atPath: paths.tntPath)
        ghosttyExists = fileManager.fileExists(atPath: paths.ghosttyPath)

        tntText = readText(path: paths.tntPath, fallback: Self.defaultTNTConfigText, fileManager: fileManager)
        ghosttyText = readText(path: paths.ghosttyPath, fallback: Self.defaultGhosttyConfigText, fileManager: fileManager)
        savedTntText = tntText
        savedGhosttyText = ghosttyText

        if !tntExists {
            diagnostics.append("Missing tnt.toml")
        } else if case .failure(let message) = validateTNTText(tntText) {
            diagnostics.append(message.description)
        }
        if !ghosttyExists {
            diagnostics.append("Missing config.ghostty")
        }
    }

    public mutating func createDefaultConfig() {
        if !tntExists {
            tntText = Self.defaultTNTConfigText
        }
        if !ghosttyExists {
            ghosttyText = Self.defaultGhosttyConfigText
        }
        diagnostics.removeAll { $0 == "Missing tnt.toml" || $0 == "Missing config.ghostty" }
    }

    public func parsedConfig() -> Result<TNTConfig, SaveError> {
        validateTNTText(tntText)
    }

    public mutating func applyConfig(_ config: TNTConfig) {
        tntText = Self.serialize(config: config)
        diagnostics.removeAll { $0.hasPrefix("Invalid TOML:") || $0.hasPrefix("Config validation error:") }
    }

    public mutating func upsertAgent(_ agent: TNTConfig.Agent, makeDefaultIfUnset: Bool = true) -> Result<Void, SaveError> {
        switch parsedConfig() {
        case .success(var config):
            if let index = config.agents.firstIndex(where: { $0.id == agent.id }) {
                config.agents[index] = agent
            } else {
                config.agents.append(agent)
            }
            if makeDefaultIfUnset, config.ai.defaultAgentID == nil {
                config.ai.defaultAgentID = agent.id
            }
            applyConfig(config)
            return .success(())
        case .failure(let error):
            diagnostics = [error.description]
            return .failure(error)
        }
    }

    public mutating func save(fileManager: FileManager = .default) -> Result<Void, SaveError> {
        switch validateTNTText(tntText) {
        case .success:
            break
        case .failure(let message):
            diagnostics = [message.description]
            if case .invalidTOML = message {
                return .failure(message)
            }
            return .failure(message)
        }

        do {
            try fileManager.createDirectory(atPath: paths.configDirectory, withIntermediateDirectories: true)
            try tntText.data(using: .utf8)?.write(to: URL(fileURLWithPath: paths.tntPath), options: [.atomic])
            try ghosttyText.data(using: .utf8)?.write(to: URL(fileURLWithPath: paths.ghosttyPath), options: [.atomic])
            savedTntText = tntText
            savedGhosttyText = ghosttyText
            tntExists = true
            ghosttyExists = true
            diagnostics = []
            return .success(())
        } catch {
            let message = error.localizedDescription
            diagnostics = [message.description]
            return .failure(.writeFailed(message))
        }
    }

    public static let defaultTNTConfigText = """
    [ui]
    appearance = "system"

    [ai]
    enabled = true
    context_lines = 200

    [keybindings]
    ai_mode = "cmd+i"

    [safety]
    confirm_run_command = true
    confirm_file_edit = true
    confirm_high_risk = true

    [[agents]]
    id = "codex"
    name = "Codex"
    transport = "stdio"
    command = "codex-acp"
    args = []
    """

    public static let defaultGhosttyConfigText = """
    # TNT terminal appearance
    font-family = "JetBrains Mono"
    font-size = 14
    theme = "dark:catppuccin-mocha,light:catppuccin-latte"
    cursor-style = block
    scrollback-limit = 10000
    """

    public static func serialize(config: TNTConfig) -> String {
        var lines: [String] = []
        lines.append("[ui]")
        lines.append("appearance = \"\(config.ui.appearance.rawValue)\"")
        lines.append("")
        lines.append("[ai]")
        lines.append("enabled = \(config.ai.enabled ? "true" : "false")")
        if let defaultAgentID = config.ai.defaultAgentID, !defaultAgentID.isEmpty {
            lines.append("default_agent = \"\(escape(defaultAgentID))\"")
        }
        lines.append("context_lines = \(config.ai.contextLines)")
        lines.append("")
        lines.append("[keybindings]")
        lines.append("ai_mode = \"\(escape(config.keybindings.aiMode))\"")
        lines.append("")
        lines.append("[safety]")
        lines.append("confirm_run_command = \(config.safety.confirmRunCommand ? "true" : "false")")
        lines.append("confirm_file_edit = \(config.safety.confirmFileEdit ? "true" : "false")")
        lines.append("confirm_high_risk = \(config.safety.confirmHighRisk ? "true" : "false")")
        for agent in config.agents {
            lines.append("")
            lines.append("[[agents]]")
            lines.append("id = \"\(escape(agent.id))\"")
            lines.append("name = \"\(escape(agent.name))\"")
            lines.append("transport = \"\(agent.transport.rawValue)\"")
            lines.append("command = \"\(escape(agent.command))\"")
            lines.append("args = [\(agent.args.map { "\"\(escape($0))\"" }.joined(separator: ", "))]")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private func validateTNTText(_ text: String) -> Result<TNTConfig, SaveError> {
        do {
            let doc = try TNTTOML.parse(text: text)
            let config = try Self.decode(doc: doc)
            return .success(config)
        } catch let error as TNTTOML.ParseError {
            return .failure(.invalidTOML(error.description))
        } catch let error as SaveError {
            return .failure(error)
        } catch {
            return .failure(.validation("\(error)"))
        }
    }

    private static func decode(doc: TNTTOML.Document) throws -> TNTConfig {
        var ui = TNTConfig.UI()
        if let table = doc.tables["ui"], let rawAppearance = table.string("appearance") {
            guard let appearance = TNTConfig.UI.Appearance(rawValue: rawAppearance) else {
                throw SaveError.validation("Config validation error: ui.appearance must be 'system', 'light', or 'dark'")
            }
            ui.appearance = appearance
        }

        var ai = TNTConfig.AI()
        ai.contextLines = TNTConfigLoader.defaultContextLines
        if let table = doc.tables["ai"] {
            if let enabled = table.bool("enabled") { ai.enabled = enabled }
            if let defaultAgent = table.string("default_agent") { ai.defaultAgentID = defaultAgent }
            if let contextLines = table.int("context_lines") { ai.contextLines = contextLines }
        }
        if ai.contextLines <= 0 {
            throw SaveError.validation("Config validation error: ai.context_lines must be > 0")
        }

        var safety = TNTConfig.Safety()
        if let table = doc.tables["safety"] {
            if let value = table.bool("confirm_run_command") { safety.confirmRunCommand = value }
            if let value = table.bool("confirm_file_edit") { safety.confirmFileEdit = value }
            if let value = table.bool("confirm_high_risk") { safety.confirmHighRisk = value }
        }

        var keybindings = TNTConfig.Keybindings()
        if let table = doc.tables["keybindings"], let aiMode = table.string("ai_mode") {
            let trimmed = aiMode.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                throw SaveError.validation("Config validation error: keybindings.ai_mode must be non-empty")
            }
            keybindings.aiMode = trimmed
        }

        let agents = try (doc.arrayTables["agents"] ?? []).map { table -> TNTConfig.Agent in
            guard let id = table.string("id"), !id.isEmpty else {
                throw SaveError.validation("Config validation error: Each [[agents]] entry requires a non-empty id")
            }
            guard let name = table.string("name"), !name.isEmpty else {
                throw SaveError.validation("Config validation error: Agent '\(id)' requires a non-empty name")
            }
            guard let command = table.string("command"), !command.isEmpty else {
                throw SaveError.validation("Config validation error: Agent '\(id)' requires a non-empty command")
            }
            let transportRaw = table.string("transport") ?? "stdio"
            guard let transport = TNTConfig.Agent.Transport(rawValue: transportRaw) else {
                throw SaveError.validation("Config validation error: Agent '\(id)' has unsupported transport '\(transportRaw)' (only 'stdio' supported)")
            }
            return TNTConfig.Agent(
                id: id,
                name: name,
                transport: transport,
                command: command,
                args: table.arrayOfStrings("args") ?? []
            )
        }

        if let defaultAgentID = ai.defaultAgentID, !defaultAgentID.isEmpty, !agents.contains(where: { $0.id == defaultAgentID }) {
            throw SaveError.validation("Config validation error: ai.default_agent '\(defaultAgentID)' does not match any configured agent id")
        }
        return TNTConfig(ui: ui, ai: ai, agents: agents, safety: safety, keybindings: keybindings)
    }

    private func readText(path: String, fallback: String, fileManager: FileManager) -> String {
        guard fileManager.fileExists(atPath: path) else { return fallback }
        return (try? String(contentsOfFile: path, encoding: .utf8)) ?? fallback
    }

    private static func escape(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}
