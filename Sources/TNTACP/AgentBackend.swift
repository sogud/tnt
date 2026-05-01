import Foundation
import TNTConfig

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

    public init(config: Configuration, sessionStore: AgentSessionStore = AgentSessionStore(), client: ACPClient = ACPClient()) {
        self.config = config
        self.sessionStore = sessionStore
        self.client = client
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

            let task = Task.detached { [client, sessionStore] in
                var eventStream = client.events()
                let readTask = Task.detached {
                    for await msg in eventStream {
                        client.handleIncoming(msg)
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
}

