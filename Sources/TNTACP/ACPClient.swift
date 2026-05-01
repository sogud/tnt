import Foundation

public final class ACPClient: @unchecked Sendable {
    public enum ClientError: Error, CustomStringConvertible, Sendable, Equatable {
        case notStarted
        case transport(String)
        case rpc(String)

        public var description: String {
            switch self {
            case .notStarted: return "ACP client not started"
            case .transport(let m): return "ACP transport error: \(m)"
            case .rpc(let m): return "ACP RPC error: \(m)"
            }
        }
    }

    private let transport: ACPProcessTransport
    private let dispatchQueue = DispatchQueue(label: "tnt.acp.client.dispatch", qos: .userInitiated)

    private var stdoutTask: Task<Void, Never>?
    private var nextID: Int = 1
    private var pending: [Int: CheckedContinuation<JSONRPC.Response, Error>] = [:]
    private var isStarted = false

    public init(transport: ACPProcessTransport = ACPProcessTransport()) {
        self.transport = transport
    }

    public func start(commandPath: String, args: [String], cwd: String? = nil, environment: [String: String] = ProcessInfo.processInfo.environment) throws {
        let config = ACPProcessTransport.Configuration(command: commandPath, args: args, environment: environment, currentDirectoryPath: cwd)
        try transport.start(config)
        isStarted = true
    }

    public func stop() {
        stdoutTask?.cancel()
        stdoutTask = nil
        transport.kill()
        isStarted = false
    }

    public func events() -> AsyncStream<JSONRPC.Message> {
        AsyncStream { continuation in
            guard isStarted else {
                continuation.finish()
                return
            }

            stdoutTask?.cancel()
            stdoutTask = Task.detached { [transport, dispatchQueue] in
                var framer = ACPMessageFramer()
                for await chunk in transport.stdoutBytes() {
                    let bodies = framer.ingest(chunk)
                    for body in bodies {
                        do {
                            let msg = try JSONRPC.decode(body)
                            dispatchQueue.async {
                                continuation.yield(msg)
                            }
                        } catch {
                            dispatchQueue.async {
                                continuation.yield(.notification(.init(method: "tnt/error", params: AnySendable("decode_error: \(error)"))))
                            }
                        }
                    }
                }
                continuation.finish()
            }

            continuation.onTermination = { _ in
                // The owner controls stop(); don't auto-kill here.
            }
        }
    }

    public func sendRequest(method: String, params: Any? = nil) async throws -> JSONRPC.Response {
        guard isStarted else { throw ClientError.notStarted }
        let id = nextID
        nextID += 1
        let req = JSONRPC.Request(id: id, method: method, params: AnySendable(params))
        let payload = try JSONRPC.encodeRequest(req)
        let framed = frameContentLength(payload)

        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<JSONRPC.Response, Error>) in
            dispatchQueue.async {
                self.pending[id] = cont
                do {
                    try self.transport.write(framed)
                } catch {
                    self.pending.removeValue(forKey: id)
                    cont.resume(throwing: ClientError.transport(String(describing: error)))
                }
            }
        }
    }

    public func sendNotification(method: String, params: Any? = nil) throws {
        guard isStarted else { throw ClientError.notStarted }
        var dict: [String: Any] = [
            "jsonrpc": "2.0",
            "method": method
        ]
        if let params {
            dict["params"] = params
        }
        let payload = try JSONSerialization.data(withJSONObject: dict, options: [])
        let framed = frameContentLength(payload)
        try transport.write(framed)
    }

    public func handleIncoming(_ message: JSONRPC.Message) {
        if case .response(let resp) = message {
            dispatchQueue.async {
                if let cont = self.pending.removeValue(forKey: resp.id) {
                    cont.resume(returning: resp)
                }
            }
        }
    }

    private func frameContentLength(_ json: Data) -> Data {
        let header = "Content-Length: \(json.count)\r\n\r\n"
        var out = Data(header.utf8)
        out.append(json)
        return out
    }
}
