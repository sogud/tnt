import Foundation

private func acpClientDebugLog(_ message: @autoclosure () -> String) {
    guard ProcessInfo.processInfo.environment["TNT_ACP_DEBUG"] == "1" else { return }
    FileHandle.standardError.write(Data("[tnt-acp] \(message())\n".utf8))
}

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
    private var stderrTask: Task<Void, Never>?
    private var nextID: Int = 1
    private var pending: [JSONRPC.MessageID: CheckedContinuation<JSONRPC.Response, Error>] = [:]
    private var isStarted = false
    private let requestTimeout: TimeInterval = 20

    public init(transport: ACPProcessTransport = ACPProcessTransport()) {
        self.transport = transport
    }

    deinit {
        stop()
    }

    public func start(commandPath: String, args: [String], cwd: String? = nil, environment: [String: String] = ProcessInfo.processInfo.environment) throws {
        acpClientDebugLog("client start command=\(commandPath) args=\(args) cwd=\(cwd ?? "")")
        let config = ACPProcessTransport.Configuration(command: commandPath, args: args, environment: environment, currentDirectoryPath: cwd)
        try transport.start(config)
        isStarted = true
    }

    public func stop() {
        acpClientDebugLog("client stop")
        stdoutTask?.cancel()
        stdoutTask = nil
        stderrTask?.cancel()
        stderrTask = nil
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
            stderrTask?.cancel()
            stdoutTask = Task.detached { [weak self, transport, dispatchQueue] in
                var framer = ACPMessageFramer()
                for await chunk in transport.stdoutBytes() {
                    acpClientDebugLog("client stdout chunk bytes=\(chunk.count)")
                    let bodies = framer.ingest(chunk)
                    acpClientDebugLog("client framed bodies=\(bodies.count)")
                    for body in bodies {
                        do {
                            let msg = try JSONRPC.decode(body)
                            acpClientDebugLog("client decoded message=\(msg)")
                            dispatchQueue.async {
                                if case .response(let response) = msg {
                                    continuation.yield(.notification(.init(method: "tnt/debug", params: AnySendable("received ACP response id \(response.id)"))))
                                }
                                continuation.yield(msg)
                            }
                        } catch {
                            acpClientDebugLog("client decode error=\(error) body=\(String(data: body, encoding: .utf8) ?? "<non-utf8>")")
                            dispatchQueue.async {
                                continuation.yield(.notification(.init(method: "tnt/error", params: AnySendable("decode_error: \(error)"))))
                            }
                        }
                    }
                }
                dispatchQueue.async {
                    acpClientDebugLog("client stdout ended")
                    if let self {
                        let pending = Array(self.pending.values)
                        self.pending.removeAll()
                        for cont in pending {
                            cont.resume(throwing: ClientError.transport("agent process exited"))
                        }
                    }
                    continuation.finish()
                }
            }
            stderrTask = Task.detached { [transport, dispatchQueue] in
                for await chunk in transport.stderrBytes() {
                    acpClientDebugLog("client stderr chunk bytes=\(chunk.count)")
                    guard let text = String(data: chunk, encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines),
                        !text.isEmpty else { continue }
                    dispatchQueue.async {
                        continuation.yield(.notification(.init(method: "tnt/stderr", params: AnySendable(text))))
                    }
                }
            }

            continuation.onTermination = { _ in
                // The owner controls stop(); don't auto-kill here.
            }
        }
    }

    public func sendRequest(method: String, params: Any? = nil) async throws -> JSONRPC.Response {
        guard isStarted else { throw ClientError.notStarted }
        let idValue = nextID
        nextID += 1
        let id: JSONRPC.MessageID = .int(idValue)
        let req = JSONRPC.Request(id: id, method: method, params: AnySendable(params))
        let payload = try JSONRPC.encodeRequest(req)
        let framed = frameNDJSON(payload)
        acpClientDebugLog("client send request id=\(id) method=\(method)")

        return try await withCheckedThrowingContinuation { (cont: CheckedContinuation<JSONRPC.Response, Error>) in
            dispatchQueue.async {
                self.pending[id] = cont
                do {
                    try self.transport.write(framed)
                } catch {
                    acpClientDebugLog("client write failed id=\(id) method=\(method) error=\(error)")
                    self.pending.removeValue(forKey: id)
                    cont.resume(throwing: ClientError.transport(String(describing: error)))
                    return
                }
                self.dispatchQueue.asyncAfter(deadline: .now() + self.requestTimeout) {
                    guard let pending = self.pending.removeValue(forKey: id) else { return }
                    acpClientDebugLog("client timeout id=\(id) method=\(method)")
                    pending.resume(throwing: ClientError.rpc("\(method) timed out after \(Int(self.requestTimeout))s"))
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
        let framed = frameNDJSON(payload)
        try transport.write(framed)
    }

    public func handleIncoming(_ message: JSONRPC.Message) {
        if case .response(let resp) = message {
            dispatchQueue.async {
                if let cont = self.pending.removeValue(forKey: resp.id) {
                    acpClientDebugLog("client matched response id=\(resp.id)")
                    cont.resume(returning: resp)
                } else {
                    acpClientDebugLog("client unmatched response id=\(resp.id)")
                }
            }
        }
    }

    public func sendResponse(id: JSONRPC.MessageID, result: Any? = nil) throws {
        let payload = try JSONRPC.encodeResponse(id: id, result: AnySendable(result))
        try transport.write(frameNDJSON(payload))
    }

    public func sendError(id: JSONRPC.MessageID, code: Int, message: String, data: Any? = nil) throws {
        let payload = try JSONRPC.encodeError(id: id, code: code, message: message, data: data)
        try transport.write(frameNDJSON(payload))
    }

    private func frameNDJSON(_ json: Data) -> Data {
        var out = Data()
        out.append(json)
        out.append(0x0A) // '\n'
        return out
    }
}
