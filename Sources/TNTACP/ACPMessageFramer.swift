import Foundation

public struct ACPMessageFramer: Sendable, Equatable {
    public enum Mode: Sendable, Equatable {
        case unknown
        case contentLength
        case newlineDelimited
    }

    private var mode: Mode = .unknown
    private var buffer = Data()

    public init() {}

    public mutating func ingest(_ data: Data) -> [Data] {
        guard !data.isEmpty else { return [] }
        buffer.append(data)

        var out: [Data] = []
        while true {
            switch mode {
            case .unknown:
                if looksLikeContentLength(buffer) {
                    mode = .contentLength
                    continue
                }
                if buffer.contains(0x0A) { // '\n'
                    mode = .newlineDelimited
                    continue
                }
                return out

            case .contentLength:
                guard let msg = popContentLengthMessage() else { return out }
                out.append(msg)

            case .newlineDelimited:
                guard let msg = popNDJSONMessage() else { return out }
                out.append(msg)
            }
        }
    }

    private func looksLikeContentLength(_ data: Data) -> Bool {
        // We accept a leading "Content-Length:" header anywhere near the start.
        let prefixLimit = min(data.count, 128)
        let prefix = data.prefix(prefixLimit)
        guard let s = String(data: prefix, encoding: .utf8) else { return false }
        return s.lowercased().contains("content-length:")
    }

    private mutating func popContentLengthMessage() -> Data? {
        guard let headerEnd = findHeaderTerminator(in: buffer) else { return nil }
        let headerData = buffer.prefix(headerEnd)
        guard let headerString = String(data: headerData, encoding: .utf8) else { return nil }

        var contentLength: Int?
        for line in headerString.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: true)
            guard parts.count == 2 else { continue }
            if parts[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "content-length" {
                contentLength = Int(parts[1].trimmingCharacters(in: .whitespacesAndNewlines))
                break
            }
        }
        guard let len = contentLength, len >= 0 else { return nil }

        let bodyStart = headerEnd + 4 // \r\n\r\n or \n\n best-effort; we search for \r\n\r\n but accept \n\n by treating as 4? We'll normalize below.
        // headerEnd points at first \r in \r\n\r\n (or \n\n mapped); so body starts after terminator.
        let actualBodyStart = headerEnd + headerTerminatorLength(in: buffer, at: headerEnd)

        let needed = actualBodyStart + len
        guard buffer.count >= needed else { return nil }

        let body = buffer.subdata(in: actualBodyStart..<needed)
        buffer.removeSubrange(0..<needed)
        return body
    }

    private func headerTerminatorLength(in data: Data, at index: Int) -> Int {
        // Prefer \r\n\r\n (4 bytes) else \n\n (2 bytes).
        if data.count >= index + 4 {
            let term = data.subdata(in: index..<(index + 4))
            if term == Data([0x0D, 0x0A, 0x0D, 0x0A]) { return 4 }
        }
        if data.count >= index + 2 {
            let term = data.subdata(in: index..<(index + 2))
            if term == Data([0x0A, 0x0A]) { return 2 }
        }
        return 4
    }

    private func findHeaderTerminator(in data: Data) -> Int? {
        // \r\n\r\n
        if let idx = data.firstRange(of: Data([0x0D, 0x0A, 0x0D, 0x0A]))?.lowerBound {
            return idx
        }
        // \n\n
        if let idx = data.firstRange(of: Data([0x0A, 0x0A]))?.lowerBound {
            return idx
        }
        return nil
    }

    private mutating func popNDJSONMessage() -> Data? {
        guard let newline = buffer.firstIndex(of: 0x0A) else { return nil }
        let lineData = buffer.prefix(upTo: newline)
        buffer.removeSubrange(0...newline)

        let trimmed = lineData.drop(while: { $0 == 0x0D || $0 == 0x0A || $0 == 0x20 || $0 == 0x09 })
        guard !trimmed.isEmpty else { return nil }
        return Data(trimmed)
    }
}

