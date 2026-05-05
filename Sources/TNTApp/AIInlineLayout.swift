import Foundation

enum AIInlineLineKind {
    case status
    case user
    case assistant
    case draft
    case collapsed
}

struct AIInlineRenderableLine {
    let label: String?
    let text: String
    let kind: AIInlineLineKind
    let isDraft: Bool
}

struct AIInlineLayoutResult {
    let labelCol: Int
    let contentCol: Int
    let width: Int
    let startRow: Int
    let lines: [AIInlineRenderableLine]
}

struct AIInlineLayout {
    var cols: Int
    var rows: Int
    var anchorCol: Int
    var anchorRow: Int
    var isActive: Bool
    var isBusy: Bool
    var statusText: String
    var turns: [AIConversationTurn]
    var hiddenTurnCount: Int
    var draft: String

    func make() -> AIInlineLayoutResult? {
        guard cols > 24, rows > 1 else { return nil }

        let inset = 3
        let labelCol = inset
        let contentCol = labelCol
        let width = max(18, min(88, cols - contentCol - inset))
        guard width >= 18 else { return nil }

        var lines = renderableLines(width: width)
        let maxVisibleRows = max(1, min(10, rows - 2))
        if lines.count > maxVisibleRows {
            let header = Array(lines.prefix(1))
            let tail = Array(lines.suffix(max(0, maxVisibleRows - 1)))
            lines = header + tail
        }

        let startRow = max(0, rows - lines.count - 1)

        return AIInlineLayoutResult(
            labelCol: labelCol,
            contentCol: contentCol,
            width: width,
            startRow: startRow,
            lines: lines
        )
    }

    private func renderableLines(width: Int) -> [AIInlineRenderableLine] {
        var lines: [AIInlineRenderableLine] = []
        let shouldShowStatus = isActive || isBusy || statusText.hasPrefix("failed")
        if shouldShowStatus {
            lines.append(AIInlineRenderableLine(label: nil, text: "codex \(statusText)", kind: .status, isDraft: false))
        }

        if hiddenTurnCount > 0 {
            lines.append(AIInlineRenderableLine(label: nil, text: "… \(hiddenTurnCount) earlier messages", kind: .collapsed, isDraft: false))
        }

        for turn in turns {
            let kind: AIInlineLineKind = turn.role == .user ? .user : .assistant
            for wrapped in Self.wrap(turn.text, width: width) {
                lines.append(AIInlineRenderableLine(label: nil, text: wrapped, kind: kind, isDraft: false))
            }
        }

        if isActive && !isBusy {
            if !turns.isEmpty {
                lines.append(AIInlineRenderableLine(label: nil, text: "", kind: .draft, isDraft: false))
            }
            let draftLines = Self.wrap(draft, width: width)
            for (offset, wrapped) in draftLines.enumerated() {
                lines.append(AIInlineRenderableLine(
                    label: nil,
                    text: wrapped,
                    kind: .draft,
                    isDraft: offset == draftLines.count - 1
                ))
            }
        }

        return lines
    }

    static func wrap(_ text: String, width: Int) -> [String] {
        guard width > 0 else { return [""] }
        guard !text.isEmpty else { return [""] }

        var result: [String] = []
        for rawLine in text.components(separatedBy: .newlines) {
            var line = ""
            var used = 0
            for character in rawLine {
                let charWidth = displayWidth(of: character)
                if used > 0 && used + charWidth > width {
                    result.append(line)
                    line = ""
                    used = 0
                }
                line.append(character)
                used += charWidth
            }
            result.append(line)
        }
        return result.isEmpty ? [""] : result
    }

    static func displayWidth(of text: String) -> Int {
        text.reduce(0) { $0 + displayWidth(of: $1) }
    }

    static func displayWidth(of character: Character) -> Int {
        for scalar in String(character).unicodeScalars {
            if scalar.value >= 0x1100 {
                return 2
            }
        }
        return 1
    }
}
