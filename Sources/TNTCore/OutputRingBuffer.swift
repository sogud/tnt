import Foundation

public final class OutputRingBuffer {
    private let capacityLines: Int
    private var storage: [String?]
    private var startIndex: Int = 0
    private var count: Int = 0
    private var partialLine: String = ""

    public init(capacityLines: Int = 5_000) {
        self.capacityLines = max(1, capacityLines)
        self.storage = Array(repeating: nil, count: self.capacityLines)
    }

    public func append(line: String) {
        guard !line.isEmpty else { return }

        if count < capacityLines {
            let idx = (startIndex + count) % capacityLines
            storage[idx] = line
            count += 1
            return
        }

        storage[startIndex] = line
        startIndex = (startIndex + 1) % capacityLines
    }

    public func append(output data: Data) {
        guard !data.isEmpty else { return }
        append(text: String(decoding: data, as: UTF8.self))
    }

    public func append(text: String) {
        guard !text.isEmpty else { return }

        let combined = partialLine + text
        let parts = combined.split(separator: "\n", omittingEmptySubsequences: false)

        if combined.hasSuffix("\n") {
            partialLine = ""
        } else {
            partialLine = String(parts.last ?? "")
        }

        // If the combined chunk ends with a newline, `split` yields a trailing empty part.
        let lineCountToAppend = combined.hasSuffix("\n") ? max(0, parts.count - 1) : max(0, parts.count - 1)
        if lineCountToAppend > 0 {
            for idx in 0..<lineCountToAppend {
                append(line: String(parts[idx]))
            }
        }
    }

    public func recentTail(lineLimit: Int) -> String {
        let limit = max(0, lineLimit)
        if limit == 0 || count == 0 { return "" }

        let wanted = min(limit, count)
        let first = count - wanted

        var lines: [String] = []
        lines.reserveCapacity(wanted + (partialLine.isEmpty ? 0 : 1))

        for offset in 0..<wanted {
            let idx = (startIndex + first + offset) % capacityLines
            if let line = storage[idx] {
                lines.append(line)
            }
        }

        if !partialLine.isEmpty {
            lines.append(partialLine)
        }

        return lines.joined(separator: "\n")
    }
}
