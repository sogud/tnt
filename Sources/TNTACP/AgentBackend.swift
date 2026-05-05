import Foundation
import TNTConfig
import TNTSafety

public protocol AgentBackend: Sendable {
    func submit(prompt: String, context: TerminalContextSnapshot) -> AsyncStream<AgentEvent>
    func cancel()
    func end()
}

public struct TerminalContextSnapshot: Sendable, Equatable {
    public var cwd: String?
    public var gitBranch: String?
    public var selectedText: String?
    public var lastCommand: String?
    public var lastExitCode: Int?
    public var recentOutputTail: String

    public init(
        cwd: String?,
        gitBranch: String?,
        selectedText: String?,
        lastCommand: String?,
        lastExitCode: Int?,
        recentOutputTail: String
    ) {
        self.cwd = cwd
        self.gitBranch = gitBranch
        self.selectedText = selectedText
        self.lastCommand = lastCommand
        self.lastExitCode = lastExitCode
        self.recentOutputTail = recentOutputTail
    }
}

public final class ACPAgentBackend: AgentBackend, @unchecked Sendable {
    public struct Configuration: Sendable, Equatable {
        public var agent: TNTConfig.Agent
        public var resolvedCommandPath: String
        public var cwd: String?

        public init(agent: TNTConfig.Agent, resolvedCommandPath: String, cwd: String?) {
            self.agent = agent
            self.resolvedCommandPath = resolvedCommandPath
            self.cwd = cwd
        }
    }

    private let client: ACPClient
    private let config: Configuration
    private let sessionStore: AgentSessionStore
    private let terminalStore = TerminalStore()

    public var configuredCommandPath: String {
        config.resolvedCommandPath
    }

    public init(config: Configuration, sessionStore: AgentSessionStore = AgentSessionStore(), client: ACPClient = ACPClient()) {
        self.config = config
        self.sessionStore = sessionStore
        self.client = client
    }

    deinit {
        end()
    }

    public func submit(prompt: String, context: TerminalContextSnapshot) -> AsyncStream<AgentEvent> {
        AsyncStream { continuation in
            do {
                try sessionStore.ensureStarted(client: client, config: config)
            } catch {
                continuation.yield(.error(message: "Failed to start agent: \(error)"))
                continuation.finish()
                return
            }

            let task = Task.detached { [client, sessionStore, self] in
                let eventStream = client.events()
                let readTask = Task.detached {
                    for await msg in eventStream {
                        client.handleIncoming(msg)
                        if case .request(let req) = msg {
                            if await self.handleAutoClientMethods(request: req) {
                                continue
                            }
                            if let event = sessionStore.mapToEvent(msg) {
                                continuation.yield(event)
                            } else {
                                continuation.yield(.error(message: "Unsupported ACP request: \(req.method)"))
                                try? client.sendError(id: req.id, code: -32601, message: "Unsupported ACP request: \(req.method)")
                            }
                            continue
                        }
                        if let event = sessionStore.mapToEvent(msg) {
                            continuation.yield(event)
                        }
                    }
                    continuation.finish()
                }

                await sessionStore.sendPrompt(client: client, prompt: prompt, context: context, continuation: continuation)
                _ = await readTask.result
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    public func cancel() {
        sessionStore.cancel(client: client)
    }

    public func end() {
        sessionStore.end(client: client)
    }

    public func respondPermission(id: JSONRPC.MessageID, selectedOptionId: String?) {
        let outcome: [String: Any]
        if let selectedOptionId {
            outcome = ["outcome": "selected", "optionId": selectedOptionId]
        } else {
            outcome = ["outcome": "cancelled"]
        }
        do {
            try client.sendResponse(id: id, result: ["outcome": outcome])
        } catch {
            // Best-effort.
        }
    }

    public func approveWriteTextFile(id: JSONRPC.MessageID, path: String, content: String) async -> Result<Void, Error> {
        do {
            try FileEditApplier.applyReplace(path: path, newContents: content)
            try client.sendResponse(id: id, result: NSNull())
            return .success(())
        } catch {
            do {
                try client.sendError(id: id, code: -32603, message: "write failed", data: "\(error)")
            } catch {}
            return .failure(error)
        }
    }

    public func approveTerminalCreate(id: JSONRPC.MessageID, command: String, args: [String], cwd: String?) async -> Result<String, Error> {
        let terminalId = "term_" + UUID().uuidString
        terminalStore.create(id: terminalId)
        do {
            try client.sendResponse(id: id, result: ["terminalId": terminalId])
        } catch {
            return .failure(error)
        }

        let fullCommand = ([command] + args).map(shellEscape).joined(separator: " ")
        Task.detached { [terminalStore] in
            let result = await CommandExecutor.runShell(fullCommand, cwd: cwd)
            terminalStore.complete(id: terminalId, output: result.stdout + result.stderr, exitCode: result.exitCode)
        }
        return .success(terminalId)
    }

    public func denyRequest(id: JSONRPC.MessageID, message: String = "Denied") {
        do {
            try client.sendError(id: id, code: -32603, message: message)
        } catch {}
    }

    private func handleAutoClientMethods(request: JSONRPC.Request) async -> Bool {
        guard let params = request.params?.value as? [String: Any] else { return false }
        switch request.method {
        case "terminal/output":
            guard let terminalId = params["terminalId"] as? String else { return false }
            let snapshot = terminalStore.snapshot(id: terminalId)
            let exitStatus: Any?
            if let exitCode = snapshot.exitCode {
                exitStatus = ["exitCode": Int(exitCode), "signal": NSNull()]
            } else {
                exitStatus = NSNull()
            }
            do {
                try client.sendResponse(id: request.id, result: [
                    "output": snapshot.output,
                    "truncated": false,
                    "exitStatus": exitStatus
                ])
            } catch {}
            return true

        case "terminal/wait_for_exit":
            guard let terminalId = params["terminalId"] as? String else { return false }
            Task.detached { [client, terminalStore] in
                let exitCode = await terminalStore.waitForExit(id: terminalId)
                do {
                    try client.sendResponse(id: request.id, result: ["exitCode": exitCode.map(Int.init) as Any, "signal": NSNull()])
                } catch {}
            }
            return true

        case "terminal/kill":
            // We don't have process handles; best-effort mark as exited.
            if let terminalId = params["terminalId"] as? String {
                terminalStore.complete(id: terminalId, output: terminalStore.snapshot(id: terminalId).output, exitCode: -1)
            }
            do { try client.sendResponse(id: request.id, result: NSNull()) } catch {}
            return true

        case "terminal/release":
            if let terminalId = params["terminalId"] as? String {
                terminalStore.release(id: terminalId)
            }
            do { try client.sendResponse(id: request.id, result: NSNull()) } catch {}
            return true

        default:
            return false
        }
    }

    private func shellEscape(_ s: String) -> String {
        if s.allSatisfy({ $0.isLetter || $0.isNumber || "-_./".contains($0) }) {
            return s
        }
        // Single-quote escaping: ' -> '\''.
        return "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

private final class TerminalStore: @unchecked Sendable {
    private struct Record {
        var output: String
        var exitCode: Int32?
        var continuation: [CheckedContinuation<Int32?, Never>]
    }

    private let lock = NSLock()
    private var records: [String: Record] = [:]

    @discardableResult
    private func withLock<T>(_ body: () -> T) -> T {
        lock.lock()
        defer { lock.unlock() }
        return body()
    }

    func create(id: String) {
        withLock {
            records[id] = Record(output: "", exitCode: nil, continuation: [])
        }
    }

    func complete(id: String, output: String, exitCode: Int32) {
        let conts = withLock { () -> [CheckedContinuation<Int32?, Never>] in
            var rec = records[id] ?? Record(output: "", exitCode: nil, continuation: [])
            rec.output = output
            rec.exitCode = exitCode
            let conts = rec.continuation
            rec.continuation = []
            records[id] = rec
            return conts
        }

        for c in conts {
            c.resume(returning: exitCode)
        }
    }

    func snapshot(id: String) -> (output: String, exitCode: Int32?) {
        let rec = withLock { records[id] }
        return (rec?.output ?? "", rec?.exitCode)
    }

    func waitForExit(id: String) async -> Int32? {
        if let exit = withLock({ records[id]?.exitCode }) {
            return exit
        }

        return await withCheckedContinuation { cont in
            withLock {
                if var rec = records[id] {
                    rec.continuation.append(cont)
                    records[id] = rec
                } else {
                    cont.resume(returning: nil)
                }
            }
        }
    }

    func release(id: String) {
        withLock {
            records.removeValue(forKey: id)
        }
    }
}
