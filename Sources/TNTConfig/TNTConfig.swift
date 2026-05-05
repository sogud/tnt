import Foundation

public struct TNTConfig: Sendable, Equatable {
    public struct UI: Sendable, Equatable {
        public enum Appearance: String, CaseIterable, Sendable, Equatable {
            case system
            case light
            case dark
        }

        public var appearance: Appearance

        public init(appearance: Appearance = .system) {
            self.appearance = appearance
        }
    }

    public struct AI: Sendable, Equatable {
        public var enabled: Bool
        public var defaultAgentID: String?
        public var contextLines: Int

        public init(enabled: Bool = true, defaultAgentID: String? = nil, contextLines: Int = 200) {
            self.enabled = enabled
            self.defaultAgentID = defaultAgentID
            self.contextLines = contextLines
        }
    }

    public struct Agent: Sendable, Equatable, Identifiable {
        public enum Transport: String, Sendable, Equatable {
            case stdio
        }

        public var id: String
        public var name: String
        public var transport: Transport
        public var command: String
        public var args: [String]

        public init(
            id: String,
            name: String,
            transport: Transport = .stdio,
            command: String,
            args: [String] = []
        ) {
            self.id = id
            self.name = name
            self.transport = transport
            self.command = command
            self.args = args
        }
    }

    public struct Safety: Sendable, Equatable {
        public var confirmRunCommand: Bool
        public var confirmFileEdit: Bool
        public var confirmHighRisk: Bool

        public init(confirmRunCommand: Bool = true, confirmFileEdit: Bool = true, confirmHighRisk: Bool = true) {
            self.confirmRunCommand = confirmRunCommand
            self.confirmFileEdit = confirmFileEdit
            self.confirmHighRisk = confirmHighRisk
        }
    }

    public struct Keybindings: Sendable, Equatable {
        public var aiMode: String

        public init(aiMode: String = "cmd+i") {
            self.aiMode = aiMode
        }
    }

    public var ui: UI
    public var ai: AI
    public var agents: [Agent]
    public var safety: Safety
    public var keybindings: Keybindings

    public init(ui: UI = UI(), ai: AI = AI(), agents: [Agent] = [], safety: Safety = Safety(), keybindings: Keybindings = Keybindings()) {
        self.ui = ui
        self.ai = ai
        self.agents = agents
        self.safety = safety
        self.keybindings = keybindings
    }
}

public struct TNTConfigDiagnostics: Sendable, Equatable {
    public enum Severity: String, Sendable, Equatable {
        case info
        case warning
        case error
    }

    public struct Item: Sendable, Equatable, Identifiable {
        public var id: UUID = UUID()
        public var severity: Severity
        public var message: String

        public init(severity: Severity, message: String) {
            self.severity = severity
            self.message = message
        }
    }

    public var items: [Item]

    public init(items: [Item] = []) {
        self.items = items
    }

    public var hasErrors: Bool {
        items.contains(where: { $0.severity == .error })
    }
}
