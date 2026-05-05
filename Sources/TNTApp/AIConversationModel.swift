import Foundation

enum AIConversationRole {
    case user
    case assistant
}

struct AIConversationTurn {
    let role: AIConversationRole
    var text: String
}

final class AIConversationModel {
    var draft = ""
    private(set) var turns: [AIConversationTurn] = []

    var isEmpty: Bool {
        turns.isEmpty && draft.isEmpty
    }

    var legacyLines: [String] {
        turns.map(\.text)
    }

    func reset() {
        draft = ""
        turns.removeAll()
    }

    func clearDraft() {
        draft = ""
    }

    func appendUserPrompt(_ text: String) {
        let normalized = Self.normalize(text)
        guard !normalized.isEmpty else { return }
        turns.append(AIConversationTurn(role: .user, text: normalized))
        trim()
    }

    func appendAssistantText(_ text: String) {
        let normalized = Self.normalize(text)
        guard !normalized.isEmpty else { return }
        if turns.last?.role == .assistant {
            turns[turns.count - 1].text += normalized
        } else {
            turns.append(AIConversationTurn(role: .assistant, text: normalized))
        }
        trim()
    }

    func visibleTurns(maxTurns: Int) -> (hiddenCount: Int, turns: [AIConversationTurn]) {
        guard turns.count > maxTurns else {
            return (0, turns)
        }
        return (turns.count - maxTurns, Array(turns.suffix(maxTurns)))
    }

    private func trim() {
        if turns.count > 12 {
            turns = Array(turns.suffix(12))
        }
    }

    private static func normalize(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
