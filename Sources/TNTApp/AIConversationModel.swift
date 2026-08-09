import Foundation

enum AIConversationRole {
    case user
    case assistant
}

struct AIConversationTurn {
    let role: AIConversationRole
    var text: String
}

enum AIConversationStatus: Equatable {
    case idle
    case starting
    case thinking
    case typing
    case tool(String)
    case waitingForPermission
    case failed(String)
    case done

    var isBusy: Bool {
        switch self {
        case .starting, .thinking, .typing, .tool, .waitingForPermission:
            return true
        case .idle, .failed, .done:
            return false
        }
    }

    var shortLabel: String {
        switch self {
        case .idle:
            return "ready"
        case .starting:
            return "starting"
        case .thinking:
            return "thinking"
        case .typing:
            return "typing"
        case .tool(let title):
            return "running \(title)"
        case .waitingForPermission:
            return "approval"
        case .failed:
            return "failed"
        case .done:
            return "done"
        }
    }
}

struct AIConversationSessionIdentity: Equatable {
    let id: UUID
    var title: String
    var agentId: String?
    var boundTerminalSessionId: UUID?
    var createdAt: Date
    var updatedAt: Date
}

final class AIConversationSession {
    var identity: AIConversationSessionIdentity
    let conversation = AIConversationModel()
    var status: AIConversationStatus = .idle
    var contextLine = ""

    init(identity: AIConversationSessionIdentity) {
        self.identity = identity
    }

    var id: UUID { identity.id }
    var title: String { identity.title }
    var draft: String {
        get { conversation.draft }
        set {
            conversation.draft = newValue
            touch()
        }
    }

    func touch(date: Date = Date()) {
        identity.updatedAt = date
    }

    func setStatus(_ status: AIConversationStatus) {
        self.status = status
        touch()
    }

    func setContextLine(_ contextLine: String) {
        self.contextLine = contextLine
        touch()
    }

    func autoTitle(from prompt: String) {
        guard identity.title == AIConversationStore.defaultTitle else { return }
        let normalized = prompt
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return }
        let maxLength = 36
        if normalized.count > maxLength {
            let end = normalized.index(normalized.startIndex, offsetBy: maxLength)
            identity.title = String(normalized[..<end]) + "…"
        } else {
            identity.title = normalized
        }
        touch()
    }
}

final class AIConversationStore {
    static let defaultTitle = "New AI Session"

    private(set) var sessions: [AIConversationSession] = []
    private(set) var selectedSessionID: UUID?

    var selectedSession: AIConversationSession? {
        guard let selectedSessionID else { return nil }
        return session(id: selectedSessionID)
    }

    var sessionCount: Int { sessions.count }

    @discardableResult
    func create(boundTerminalSessionId: UUID?, agentId: String? = nil, title: String = AIConversationStore.defaultTitle) -> AIConversationSession {
        let now = Date()
        let session = AIConversationSession(
            identity: AIConversationSessionIdentity(
                id: UUID(),
                title: title,
                agentId: agentId,
                boundTerminalSessionId: boundTerminalSessionId,
                createdAt: now,
                updatedAt: now
            )
        )
        sessions.append(session)
        selectedSessionID = session.id
        return session
    }

    func session(id: UUID) -> AIConversationSession? {
        sessions.first { $0.id == id }
    }

    @discardableResult
    func select(id: UUID) -> AIConversationSession? {
        guard let session = session(id: id) else { return nil }
        selectedSessionID = id
        session.touch()
        return session
    }

    @discardableResult
    func ensureSelected(boundTerminalSessionId: UUID?) -> AIConversationSession {
        if let selectedSession {
            return selectedSession
        }
        if let existing = sessions.first(where: { $0.identity.boundTerminalSessionId == boundTerminalSessionId }) {
            selectedSessionID = existing.id
            return existing
        }
        return create(boundTerminalSessionId: boundTerminalSessionId)
    }

    @discardableResult
    func close(id: UUID, fallbackTerminalSessionId: UUID?) -> AIConversationSession {
        sessions.removeAll { $0.id == id }
        if selectedSessionID == id {
            selectedSessionID = sessions.last?.id
        }
        return ensureSelected(boundTerminalSessionId: fallbackTerminalSessionId)
    }

    func reset() {
        sessions.removeAll()
        selectedSessionID = nil
    }
}

final class AIConversationCoordinator {
    private var sessionByTerminalBinding: [UUID: UUID] = [:]

    func currentSessionID(for terminalBindingID: UUID) -> UUID? {
        sessionByTerminalBinding[terminalBindingID]
    }

    func bind(sessionID: UUID, to terminalBindingID: UUID) {
        sessionByTerminalBinding[terminalBindingID] = sessionID
    }

    func unbind(sessionID: UUID) {
        sessionByTerminalBinding = sessionByTerminalBinding.filter { $0.value != sessionID }
    }

    func reset() {
        sessionByTerminalBinding.removeAll()
    }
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
