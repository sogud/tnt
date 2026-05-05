import Foundation

public final class AgentSessionStore: @unchecked Sendable {
    public enum SessionError: Error, CustomStringConvertible, Sendable, Equatable {
        case startFailed(String)

        public var description: String {
            switch self {
            case .startFailed(let m): return m
            }
        }
    }

    private let lock = NSLock()
    private var started = false
    private var initialized = false
    private var sessionId: String?
    private var pendingPermissionRequests: Set<JSONRPC.MessageID> = []

    public init() {}

    @discardableResult
    private func withLock<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    public func ensureStarted(client: ACPClient, config: ACPAgentBackend.Configuration) throws {
        let shouldStart = withLock { !started }
        guard shouldStart else { return }
        do {
            try client.start(commandPath: config.resolvedCommandPath, args: config.agent.args, cwd: config.cwd)
            withLock {
                started = true
                initialized = false
                sessionId = nil
                pendingPermissionRequests = []
            }
        } catch {
            withLock {
                started = false
                initialized = false
                sessionId = nil
                pendingPermissionRequests = []
            }
            throw error
        }
    }

    public func ensureInitialized(client: ACPClient) async -> String? {
        let needsInit = withLock { started && !initialized }
        guard needsInit else { return nil }
        do {
            let params: [String: Any] = [
                "protocolVersion": 1,
                "clientInfo": ["name": "tnt", "title": "TNT", "version": "0.0.0"],
                "clientCapabilities": [
                    "terminal": true,
                    "fs": [
                        "readTextFile": false,
                        "writeTextFile": true
                    ]
                ]
            ]
            _ = try await client.sendRequest(method: "initialize", params: params)
            withLock {
                initialized = true
            }
            return nil
        } catch {
            return "initialize failed: \(error)"
        }
    }

    public func sendPrompt(client: ACPClient, prompt: String, context: TerminalContextSnapshot, continuation: AsyncStream<AgentEvent>.Continuation) async {
        if let initWarning = await ensureInitialized(client: client) {
            continuation.yield(.error(message: initWarning))
            continuation.yield(.done)
            return
        }

        do {
            let sessId = try await ensureSession(client: client, context: context)
            let promptBlocks: [[String: Any]] = [
                ["type": "text", "text": contextBlockText(context)],
                ["type": "text", "text": prompt]
            ]

            let resp = try await client.sendRequest(method: "session/prompt", params: ["sessionId": sessId, "prompt": promptBlocks])

            if let err = resp.error {
                continuation.yield(.error(message: "\(err.code): \(err.message)"))
            } else {
                continuation.yield(.done)
            }
        } catch {
            continuation.yield(.error(message: "Prompt failed: \(error)"))
        }
    }

    private func ensureSession(client: ACPClient, context: TerminalContextSnapshot) async throws -> String {
        if let existing = withLock({ sessionId }) {
            return existing
        }

        let cwd = context.cwd ?? FileManager.default.currentDirectoryPath
        let resp = try await client.sendRequest(method: "session/new", params: ["cwd": cwd, "mcpServers": []])
        if let err = resp.error {
            throw SessionError.startFailed("session/new failed: \(err.code): \(err.message)")
        }
        guard let result = resp.result?.value as? [String: Any], let sessId = result["sessionId"] as? String else {
            throw SessionError.startFailed("session/new returned no sessionId")
        }
        withLock {
            sessionId = sessId
        }
        return sessId
    }

    private func contextBlockText(_ context: TerminalContextSnapshot) -> String {
        var parts: [String] = []
        if let cwd = context.cwd { parts.append("cwd: \(cwd)") }
        if let branch = context.gitBranch { parts.append("gitBranch: \(branch)") }
        if let lastCommand = context.lastCommand { parts.append("lastCommand: \(lastCommand)") }
        if let lastExit = context.lastExitCode { parts.append("lastExitCode: \(lastExit)") }

        let intro = "Terminal context for reference only. Answer the user's request, not this context, unless the user explicitly asks about it."
        let header = parts.isEmpty ? "\(intro)\nContext:" : "\(intro)\nContext:\n" + parts.joined(separator: "\n")
        let selection = (context.selectedText?.isEmpty == false) ? "\n\nSelected Text:\n\(context.selectedText ?? "")" : ""
        let tail = context.recentOutputTail.isEmpty ? "" : "\n\nRecent Output Tail:\n\(context.recentOutputTail)"
        return header + selection + tail
    }

    public func mapToEvent(_ msg: JSONRPC.Message) -> AgentEvent? {
        switch msg {
        case .notification(let note):
            if note.method == "tnt/error" {
                let text = (note.params?.value as? String) ?? "ACP protocol error"
                return .error(message: text)
            }
            if note.method == "tnt/stderr" {
                let text = (note.params?.value as? String) ?? "agent wrote to stderr"
                return .message(text: "[agent stderr] \(text)", format: .plain)
            }
            if note.method == "tnt/debug" {
                return nil
            }
            if note.method == "session/update" {
                guard let dict = note.params?.value as? [String: Any],
                      let update = dict["update"] as? [String: Any],
                      let kind = update["sessionUpdate"] as? String else { return nil }

                if kind == "agent_message_chunk" || kind == "user_message_chunk" || kind == "agent_thought_chunk" {
                    if let content = update["content"] as? [String: Any],
                       let type = content["type"] as? String,
                       type == "text",
                       let text = content["text"] as? String {
                        return .message(text: text, format: .plain)
                    }
                }

                if kind == "plan", let planString = update["string"] as? String {
                    return .plan(text: planString)
                }

                if kind == "tool_call" || kind == "tool_call_update" {
                    let title = (update["title"] as? String) ?? (kind == "tool_call_update" ? "Tool update" : "Tool call")
                    let status = update["status"] as? String
                    let toolKind = update["kind"] as? String
                    return .toolRequest(title: title, status: status, kind: toolKind)
                }
            }
            return nil
        case .request(let req):
            if req.method == "terminal/create" {
                if let dict = req.params?.value as? [String: Any],
                   let sessionId = dict["sessionId"] as? String,
                   let command = dict["command"] as? String {
                    let args = dict["args"] as? [String] ?? []
                    let cwd = dict["cwd"] as? String
                    return .terminalCreateRequest(id: req.id, sessionId: sessionId, command: command, args: args, cwd: cwd)
                }
            }
            if req.method == "fs/write_text_file" {
                if let dict = req.params?.value as? [String: Any],
                   let sessionId = dict["sessionId"] as? String,
                   let path = dict["path"] as? String,
                   let content = dict["content"] as? String {
                    return .writeTextFileRequest(id: req.id, sessionId: sessionId, path: path, content: content)
                }
            }
            if req.method == "session/request_permission" {
                if let dict = req.params?.value as? [String: Any],
                   let sessionId = dict["sessionId"] as? String {
                    let toolCall = dict["toolCall"] as? [String: Any]
                    let toolCallId = toolCall?["toolCallId"] as? String
                    let title = toolCall?["title"] as? String
                    let options = dict["options"] as? [[String: Any]] ?? []
                    let optionIDs = options.compactMap { $0["optionId"] as? String }
                    withLock {
                        pendingPermissionRequests.insert(req.id)
                    }
                    return .permissionRequest(id: req.id, sessionId: sessionId, toolCallId: toolCallId, title: title, optionIDs: optionIDs)
                }
            }
            return nil
        case .response:
            return nil
        }
    }

    public func cancel(client: ACPClient) {
        let state = withLock { () -> (String?, Set<JSONRPC.MessageID>) in
            let state = (sessionId, pendingPermissionRequests)
            pendingPermissionRequests = []
            return state
        }
        let sessId = state.0
        let pending = state.1
        guard let sessId else { return }
        do {
            try client.sendNotification(method: "session/cancel", params: ["sessionId": sessId])
            // ACP requires responding to outstanding permission requests with cancelled.
            for id in pending {
                try client.sendResponse(id: id, result: ["outcome": ["outcome": "cancelled"]])
            }
        } catch {
            // Best-effort; ignore.
        }
    }

    public func end(client: ACPClient) {
        client.stop()
        withLock {
            started = false
            initialized = false
            sessionId = nil
            pendingPermissionRequests = []
        }
    }
}
