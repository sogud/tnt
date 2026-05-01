import Foundation

public final class OutputRingBuffer {
    private let capacityLines: Int
    private var lines: [String] = []
    private var partialLine: String = ""

    public init(capacityLines: Int = 5_000) {
        self.capacityLines = max(1, capacityLines)
    }

    public func append(output data: Data) {
        let chunk = String(decoding: data, as: UTF8.self)
        append(text: chunk)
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

        let lineCountToAppend = combined.hasSuffix("\n") ? parts.count : max(0, parts.count - 1)
        if lineCountToAppend > 0 {
            for idx in 0..<lineCountToAppend {
                let line = String(parts[idx])
                lines.append(line)
            }
        }

        trimIfNeeded()
    }

    public func recentTail(lineLimit: Int) -> [String] {
        let limit = max(0, lineLimit)
        if limit == 0 { return [] }
        if lines.count <= limit { return lines }
        return Array(lines.suffix(limit))
    }

    private func trimIfNeeded() {
        guard lines.count > capacityLines else { return }
        lines.removeFirst(lines.count - capacityLines)
    }
}

