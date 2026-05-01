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

    public func ensureStarted(client: ACPClient, config: ACPAgentBackend.Configuration) throws {
        lock.lock()
        defer { lock.unlock() }
        guard !started else { return }
        try client.start(commandPath: config.resolvedCommandPath, args: config.agent.args, cwd: config.cwd)
        started = true
        initialized = false
        sessionId = nil
        pendingPermissionRequests = []
    }

    public func ensureInitialized(client: ACPClient) async {
        lock.lock()
        let needsInit = started && !initialized
        lock.unlock()
        guard needsInit else { return }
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
            lock.lock()
            initialized = true
            lock.unlock()
        } catch {
            // Not all ACP agents require or implement initialize; don't fail the entire session.
        }
    }

    public func sendPrompt(client: ACPClient, prompt: String, context: TerminalContextSnapshot, continuation: AsyncStream<AgentEvent>.Continuation) async {
        await ensureInitialized(client: client)

        do {
            let sessId = try await ensureSession(client: client, context: context)
            let promptBlocks: [[String: Any]] = [
                ["type": "text", "text": prompt],
                ["type": "text", "text": contextBlockText(context)]
            ]

            let resp = try await client.sendRequest(method: "session/prompt", params: ["sessionId": sessId, "prompt": promptBlocks])

            if let err = resp.error {
                continuation.yield(.error(message: "\(err.code): \(err.message)"))
            } else {
                if let result = resp.result?.value as? [String: Any], let stop = result["stopReason"] as? String {
                    continuation.yield(.message(text: "[done] \(stop)", format: .plain))
                }
                continuation.yield(.done)
            }
        } catch {
            continuation.yield(.error(message: "Prompt failed: \(error)"))
        }
    }

    private func ensureSession(client: ACPClient, context: TerminalContextSnapshot) async throws -> String {
        lock.lock()
        if let existing = sessionId {
            lock.unlock()
            return existing
        }
        lock.unlock()

        let cwd = context.cwd ?? FileManager.default.currentDirectoryPath
        let resp = try await client.sendRequest(method: "session/new", params: ["cwd": cwd, "mcpServers": []])
        if let err = resp.error {
            throw SessionError.startFailed("session/new failed: \(err.code): \(err.message)")
        }
        guard let result = resp.result?.value as? [String: Any], let sessId = result["sessionId"] as? String else {
            throw SessionError.startFailed("session/new returned no sessionId")
        }
        lock.lock()
        sessionId = sessId
        lock.unlock()
        return sessId
    }

    private func contextBlockText(_ context: TerminalContextSnapshot) -> String {
        var parts: [String] = []
        if let cwd = context.cwd { parts.append("cwd: \(cwd)") }
        if let branch = context.gitBranch { parts.append("gitBranch: \(branch)") }
        if let lastCommand = context.lastCommand { parts.append("lastCommand: \(lastCommand)") }
        if let lastExit = context.lastExitCode { parts.append("lastExitCode: \(lastExit)") }

        let header = parts.isEmpty ? "Context:" : "Context:\n" + parts.joined(separator: "\n")
        let selection = (context.selectedText?.isEmpty == false) ? "\n\nSelected Text:\n\(context.selectedText ?? "")" : ""
        let tail = context.recentOutputTail.isEmpty ? "" : "\n\nRecent Output Tail:\n\(context.recentOutputTail)"
        return header + selection + tail
    }

    public func mapToEvent(_ msg: JSONRPC.Message) -> AgentEvent? {
        switch msg {
        case .notification(let note):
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
                    lock.lock()
                    pendingPermissionRequests.insert(req.id)
                    lock.unlock()
                    return .permissionRequest(id: req.id, sessionId: sessionId, toolCallId: toolCallId, title: title, optionIDs: optionIDs)
                }
            }
            return nil
        case .response:
            return nil
        }
    }

    public func cancel(client: ACPClient) {
        lock.lock()
        let sessId = sessionId
        let pending = pendingPermissionRequests
        pendingPermissionRequests = []
        lock.unlock()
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
        lock.lock()
        started = false
        initialized = false
        sessionId = nil
        pendingPermissionRequests = []
        lock.unlock()
    }
}
