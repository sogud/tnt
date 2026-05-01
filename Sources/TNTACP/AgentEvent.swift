import Foundation

public enum AgentEvent: Sendable, Equatable {
    public enum TextFormat: String, Sendable, Equatable {
        case plain
        case markdown
    }

    case message(text: String, format: TextFormat)
    case plan(text: String)
    case toolRequest(name: String, argumentsJSON: String?)
    case commandRequest(command: String)
    case fileEditRequest(path: String, patch: String)
    case done
    case error(message: String)
}

