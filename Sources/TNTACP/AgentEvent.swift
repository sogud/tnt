import Foundation

public enum AgentEvent: Sendable, Equatable {
    public enum TextFormat: String, Sendable, Equatable {
        case plain
        case markdown
    }

    case message(text: String, format: TextFormat)
    case plan(text: String)
    case toolRequest(title: String, status: String?, kind: String?)
    case permissionRequest(id: JSONRPC.MessageID, sessionId: String, toolCallId: String?, title: String?, optionIDs: [String])
    case terminalCreateRequest(id: JSONRPC.MessageID, sessionId: String, command: String, args: [String], cwd: String?)
    case writeTextFileRequest(id: JSONRPC.MessageID, sessionId: String, path: String, content: String)
    case done
    case error(message: String)
}
