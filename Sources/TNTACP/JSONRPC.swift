import Foundation

public enum JSONRPC {
    public enum MessageID: Sendable, Hashable, Equatable, CustomStringConvertible {
        case int(Int)
        case string(String)

        public var description: String {
            switch self {
            case .int(let v): return String(v)
            case .string(let v): return v
            }
        }
    }

    public struct Request: Sendable, Equatable {
        public var id: MessageID
        public var method: String
        public var params: AnySendable?

        public init(id: MessageID, method: String, params: AnySendable?) {
            self.id = id
            self.method = method
            self.params = params
        }
    }

    public struct Response: Sendable, Equatable {
        public var id: MessageID
        public var result: AnySendable?
        public var error: RPCError?
    }

    public struct Notification: Sendable, Equatable {
        public var method: String
        public var params: AnySendable?
    }

    public struct RPCError: Sendable, Equatable {
        public var code: Int
        public var message: String
    }

    public enum Message: Sendable, Equatable {
        case request(Request)
        case response(Response)
        case notification(Notification)
    }

    public enum DecodeError: Error, CustomStringConvertible, Sendable, Equatable {
        case invalidJSON
        case invalidMessage(String)

        public var description: String {
            switch self {
            case .invalidJSON: return "Invalid JSON"
            case .invalidMessage(let m): return "Invalid JSON-RPC message: \(m)"
            }
        }
    }

    public static func decode(_ data: Data) throws -> Message {
        let obj = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        guard let dict = obj as? [String: Any] else { throw DecodeError.invalidMessage("root is not an object") }

        if let method = dict["method"] as? String {
            if let idAny = dict["id"] {
                guard let id = coerceID(idAny) else { throw DecodeError.invalidMessage("request id is not string/int") }
                return .request(.init(id: id, method: method, params: AnySendable(dict["params"])))
            }
            return .notification(.init(method: method, params: AnySendable(dict["params"])))
        }

        if let idAny = dict["id"], let id = coerceID(idAny) {
            let err: RPCError?
            if let errorDict = dict["error"] as? [String: Any],
               let code = errorDict["code"] as? Int,
               let message = errorDict["message"] as? String {
                err = RPCError(code: code, message: message)
            } else {
                err = nil
            }
            return .response(.init(id: id, result: AnySendable(dict["result"]), error: err))
        }

        throw DecodeError.invalidMessage("missing method/id")
    }

    private static func coerceID(_ any: Any) -> MessageID? {
        if let i = any as? Int { return .int(i) }
        if let s = any as? String { return .string(s) }
        return nil
    }

    public static func encodeRequest(_ req: Request) throws -> Data {
        var dict: [String: Any] = [
            "jsonrpc": "2.0",
            "id": encodeID(req.id),
            "method": req.method
        ]
        if let params = req.params?.value {
            dict["params"] = params
        }
        return try JSONSerialization.data(withJSONObject: dict, options: [])
    }

    public static func encodeResponse(id: MessageID, result: AnySendable?) throws -> Data {
        var dict: [String: Any] = [
            "jsonrpc": "2.0",
            "id": encodeID(id)
        ]
        if let value = result?.value {
            dict["result"] = value
        } else {
            dict["result"] = NSNull()
        }
        return try JSONSerialization.data(withJSONObject: dict, options: [])
    }

    public static func encodeError(id: MessageID, code: Int, message: String, data: Any? = nil) throws -> Data {
        var err: [String: Any] = ["code": code, "message": message]
        if let data { err["data"] = data }
        let dict: [String: Any] = [
            "jsonrpc": "2.0",
            "id": encodeID(id),
            "error": err
        ]
        return try JSONSerialization.data(withJSONObject: dict, options: [])
    }

    private static func encodeID(_ id: MessageID) -> Any {
        switch id {
        case .int(let v): return v
        case .string(let v): return v
        }
    }
}

public struct AnySendable: @unchecked Sendable, Equatable {
    public let value: Any?

    public init(_ value: Any?) {
        self.value = value
    }

    public static func == (lhs: AnySendable, rhs: AnySendable) -> Bool {
        // Only used in tests for nil/non-nil comparisons.
        switch (lhs.value, rhs.value) {
        case (nil, nil): return true
        default: return false
        }
    }
}
