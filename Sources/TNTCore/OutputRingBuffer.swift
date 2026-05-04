import Foundation

public final class OutputRingBuffer {
    private let capacityLines: Int
    private let capacityBytes: Int
    private var storage: [String?]
    private var storageBytes: Int = 0
    private var startIndex: Int = 0
    private var count: Int = 0
    private var partialLine: String = ""

    public init(capacityLines: Int = 5_000, capacityBytes: Int = 1_000_000) {
        self.capacityLines = max(1, capacityLines)
        self.capacityBytes = max(1, capacityBytes)
        self.storage = Array(repeating: nil, count: self.capacityLines)
    }

    public func append(line: String) {
        guard !line.isEmpty else { return }
        let boundedLine = Self.suffixWithinByteLimit(line, byteLimit: capacityBytes)
        guard !boundedLine.isEmpty else { return }
        let boundedLineBytes = boundedLine.utf8.count

        if count < capacityLines {
            let idx = (startIndex + count) % capacityLines
            storage[idx] = boundedLine
            storageBytes += boundedLineBytes
            count += 1
            enforceByteCapacity()
            return
        }

        if let old = storage[startIndex] {
            storageBytes -= old.utf8.count
        }
        storage[startIndex] = boundedLine
        storageBytes += boundedLineBytes
        startIndex = (startIndex + 1) % capacityLines
        enforceByteCapacity()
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
            partialLine = Self.suffixWithinByteLimit(String(parts.last ?? ""), byteLimit: capacityBytes)
        }

        // If the combined chunk ends with a newline, `split` yields a trailing empty part.
        let lineCountToAppend = combined.hasSuffix("\n") ? max(0, parts.count - 1) : max(0, parts.count - 1)
        if lineCountToAppend > 0 {
            for idx in 0..<lineCountToAppend {
                append(line: String(parts[idx]))
            }
        }

        enforceByteCapacity()
    }

    public func recentTail(lineLimit: Int) -> String {
        let limit = max(0, lineLimit)
        if limit == 0 { return "" }
        if count == 0 { return partialLine }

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

    private func enforceByteCapacity() {
        partialLine = Self.suffixWithinByteLimit(partialLine, byteLimit: capacityBytes)

        while retainedByteCount > capacityBytes, count > 0 {
            if let old = storage[startIndex] {
                storageBytes -= old.utf8.count
            }
            storage[startIndex] = nil
            startIndex = (startIndex + 1) % capacityLines
            count -= 1
        }

        if retainedByteCount > capacityBytes {
            partialLine = Self.suffixWithinByteLimit(partialLine, byteLimit: max(0, capacityBytes - storageBytes))
        }
    }

    private var retainedByteCount: Int {
        storageBytes + partialLine.utf8.count
    }

    private static func suffixWithinByteLimit(_ text: String, byteLimit: Int) -> String {
        guard byteLimit > 0 else { return "" }
        guard text.utf8.count > byteLimit else { return text }

        var result = ""
        result.reserveCapacity(byteLimit)
        for character in text.reversed() {
            let next = String(character) + result
            if next.utf8.count > byteLimit {
                break
            }
            result = next
        }
        return result
    }
}
