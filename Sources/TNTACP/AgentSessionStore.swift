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
    private var activePromptID: Int?

    public init() {}

    public func ensureStarted(client: ACPClient, config: ACPAgentBackend.Configuration) throws {
        lock.lock()
        defer { lock.unlock() }
        guard !started else { return }
        try client.start(commandPath: config.resolvedCommandPath, args: config.agent.args, cwd: config.cwd)
        started = true
        initialized = false
    }

    public func ensureInitialized(client: ACPClient) async {
        lock.lock()
        let needsInit = started && !initialized
        lock.unlock()
        guard needsInit else { return }
        do {
            _ = try await client.sendRequest(method: "initialize", params: ["client": "tnt", "protocolVersion": 1])
            lock.lock()
            initialized = true
            lock.unlock()
        } catch {
            // Not all ACP agents require or implement initialize; don't fail the entire session.
        }
    }

    public func sendPrompt(client: ACPClient, prompt: String, context: TerminalContextSnapshot, continuation: AsyncStream<AgentEvent>.Continuation) async {
        await ensureInitialized(client: client)

        // Minimal JSON-RPC prompt; ACP agents may ignore unknown methods. This is still useful for end-to-end wiring.
        let params: [String: Any] = [
            "prompt": prompt,
            "context": [
                "cwd": context.cwd as Any,
                "gitBranch": context.gitBranch as Any,
                "selectedText": context.selectedText as Any,
                "lastCommand": context.lastCommand as Any,
                "lastExitCode": context.lastExitCode as Any,
                "recentOutputTail": context.recentOutputTail
            ]
        ]
        do {
            let resp = try await client.sendRequest(method: "prompt", params: params)
            lock.lock()
            activePromptID = resp.id
            lock.unlock()

            if let err = resp.error {
                continuation.yield(.error(message: "\(err.code): \(err.message)"))
            } else {
                continuation.yield(.done)
            }
        } catch {
            continuation.yield(.error(message: "Prompt failed: \(error)"))
        }
    }

    public func mapToEvent(_ msg: JSONRPC.Message) -> AgentEvent? {
        switch msg {
        case .notification(let note):
            if note.method == "message" {
                if let dict = note.params?.value as? [String: Any],
                   let text = dict["text"] as? String {
                    let format = (dict["format"] as? String).flatMap(AgentEvent.TextFormat.init(rawValue:)) ?? .plain
                    return .message(text: text, format: format)
                }
            }
            if note.method == "plan" {
                if let dict = note.params?.value as? [String: Any],
                   let text = dict["text"] as? String {
                    return .plan(text: text)
                }
            }
            if note.method == "tool.request" {
                if let dict = note.params?.value as? [String: Any],
                   let name = dict["name"] as? String {
                    let args = dict["arguments"] as? String
                    return .toolRequest(name: name, argumentsJSON: args)
                }
            }
            return nil
        case .request(let req):
            // Agents may request host-side tools. Normalize minimal subset.
            if req.method == "terminal.run" {
                if let dict = req.params?.value as? [String: Any],
                   let command = dict["command"] as? String {
                    return .commandRequest(command: command)
                }
            }
            if req.method == "file.edit" {
                if let dict = req.params?.value as? [String: Any],
                   let path = dict["path"] as? String,
                   let patch = dict["patch"] as? String {
                    return .fileEditRequest(path: path, patch: patch)
                }
            }
            return nil
        case .response:
            return nil
        }
    }

    public func cancel(client: ACPClient) {
        lock.lock()
        let toCancel = activePromptID
        lock.unlock()
        guard let id = toCancel else { return }
        do {
            try client.sendNotification(method: "$/cancelRequest", params: ["id": id])
        } catch {
            // Best-effort; ignore.
        }
    }

    public func end(client: ACPClient) {
        client.stop()
        lock.lock()
        started = false
        initialized = false
        activePromptID = nil
        lock.unlock()
    }
}
