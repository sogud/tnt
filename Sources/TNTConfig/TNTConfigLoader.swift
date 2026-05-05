import Foundation

public enum TNTConfigLoader {
    public static let defaultContextLines: Int = 200

    public struct LoadResult: Sendable, Equatable {
        public var config: TNTConfig?
        public var diagnostics: TNTConfigDiagnostics

        public init(config: TNTConfig?, diagnostics: TNTConfigDiagnostics) {
            self.config = config
            self.diagnostics = diagnostics
        }
    }

    public enum LoadError: Error, CustomStringConvertible, Sendable, Equatable {
        case notFound(path: String)
        case parseError(message: String)
        case validationError(message: String)

        public var description: String {
            switch self {
            case .notFound(let path):
                return "Config not found: \(path)"
            case .parseError(let message):
                return "TOML parse error: \(message)"
            case .validationError(let message):
                return "Config validation error: \(message)"
            }
        }
    }

    public static func defaultConfigPath(fileManager: FileManager = .default) -> String {
        let home = fileManager.homeDirectoryForCurrentUser.path
        return (home as NSString).appendingPathComponent(".config/tnt/tnt.toml")
    }

    public static func load(
        fromPath path: String? = nil,
        fileManager: FileManager = .default
    ) -> LoadResult {
        let resolvedPath = path ?? defaultConfigPath(fileManager: fileManager)
        var diags: [TNTConfigDiagnostics.Item] = []

        guard fileManager.fileExists(atPath: resolvedPath) else {
            diags.append(.init(severity: .warning, message: "Missing tnt.toml at \(resolvedPath)"))
            return LoadResult(config: nil, diagnostics: TNTConfigDiagnostics(items: diags))
        }

        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: resolvedPath))
            guard let text = String(data: data, encoding: .utf8) else {
                diags.append(.init(severity: .error, message: "tnt.toml is not valid UTF-8"))
                return LoadResult(config: nil, diagnostics: TNTConfigDiagnostics(items: diags))
            }

            let doc = try TNTTOML.parse(text: text)
            let config = try decodeAndValidate(doc: doc, configPath: resolvedPath)
            return LoadResult(config: config, diagnostics: TNTConfigDiagnostics(items: diags))
        } catch let err as TNTTOML.ParseError {
            diags.append(.init(severity: .error, message: err.description))
            return LoadResult(config: nil, diagnostics: TNTConfigDiagnostics(items: diags))
        } catch let err as LoadError {
            diags.append(.init(severity: .error, message: err.description))
            return LoadResult(config: nil, diagnostics: TNTConfigDiagnostics(items: diags))
        } catch {
            diags.append(.init(severity: .error, message: "Unexpected config load error: \(error)"))
            return LoadResult(config: nil, diagnostics: TNTConfigDiagnostics(items: diags))
        }
    }

    public static func loadOrThrow(
        fromPath path: String? = nil,
        fileManager: FileManager = .default
    ) throws -> TNTConfig {
        let resolvedPath = path ?? defaultConfigPath(fileManager: fileManager)
        guard fileManager.fileExists(atPath: resolvedPath) else {
            throw LoadError.notFound(path: resolvedPath)
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: resolvedPath))
        guard let text = String(data: data, encoding: .utf8) else {
            throw LoadError.parseError(message: "tnt.toml is not valid UTF-8")
        }
        let doc = try TNTTOML.parse(text: text)
        return try decodeAndValidate(doc: doc, configPath: resolvedPath)
    }

    private static func decodeAndValidate(doc: TNTTOML.Document, configPath: String) throws -> TNTConfig {
        var ui = TNTConfig.UI()
        if let uiTable = doc.tables["ui"], let rawAppearance = uiTable.string("appearance") {
            guard let appearance = TNTConfig.UI.Appearance(rawValue: rawAppearance) else {
                throw LoadError.validationError(message: "ui.appearance must be 'system', 'light', or 'dark'")
            }
            ui.appearance = appearance
        }

        var ai = TNTConfig.AI()
        ai.contextLines = defaultContextLines

        if let aiTable = doc.tables["ai"] {
            if let enabled = aiTable.bool("enabled") { ai.enabled = enabled }
            if let defaultAgent = aiTable.string("default_agent") { ai.defaultAgentID = defaultAgent }
            if let lines = aiTable.int("context_lines") { ai.contextLines = lines }
        }

        if ai.contextLines <= 0 {
            throw LoadError.validationError(message: "ai.context_lines must be > 0")
        }

        var safety = TNTConfig.Safety()
        if let safetyTable = doc.tables["safety"] {
            if let v = safetyTable.bool("confirm_run_command") { safety.confirmRunCommand = v }
            if let v = safetyTable.bool("confirm_file_edit") { safety.confirmFileEdit = v }
            if let v = safetyTable.bool("confirm_high_risk") { safety.confirmHighRisk = v }
        }

        var keybindings = TNTConfig.Keybindings()
        if let keybindingsTable = doc.tables["keybindings"] {
            if let aiMode = keybindingsTable.string("ai_mode") {
                let trimmed = aiMode.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else {
                    throw LoadError.validationError(message: "keybindings.ai_mode must be non-empty")
                }
                keybindings.aiMode = trimmed
            }
        }

        let agentsTables = doc.arrayTables["agents"] ?? []
        let agents: [TNTConfig.Agent] = try agentsTables.map { table in
            guard let id = table.string("id"), !id.isEmpty else {
                throw LoadError.validationError(message: "Each [[agents]] entry requires a non-empty id")
            }
            guard let name = table.string("name"), !name.isEmpty else {
                throw LoadError.validationError(message: "Agent '\(id)' requires a non-empty name")
            }
            guard let command = table.string("command"), !command.isEmpty else {
                throw LoadError.validationError(message: "Agent '\(id)' requires a non-empty command")
            }
            let transportRaw = table.string("transport") ?? "stdio"
            guard let transport = TNTConfig.Agent.Transport(rawValue: transportRaw) else {
                throw LoadError.validationError(message: "Agent '\(id)' has unsupported transport '\(transportRaw)' (only 'stdio' supported)")
            }
            let args = table.arrayOfStrings("args") ?? []
            return TNTConfig.Agent(id: id, name: name, transport: transport, command: command, args: args)
        } ?? []

        if let defaultID = ai.defaultAgentID, !defaultID.isEmpty {
            guard agents.contains(where: { $0.id == defaultID }) else {
                throw LoadError.validationError(message: "ai.default_agent '\(defaultID)' does not match any configured agent id")
            }
        }

        if agents.isEmpty {
            // Not fatal for running the app, but doctor should report it.
        }

        return TNTConfig(ui: ui, ai: ai, agents: agents, safety: safety, keybindings: keybindings)
    }
}
