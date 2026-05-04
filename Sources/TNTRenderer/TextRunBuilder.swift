import AppKit
import TNTCore

public struct TextRun {
    public let text: String
    public let startCol: Int
    public let foreground: NSColor
    public let isBold: Bool
}

public final class TextRunBuilder {
    public var defaultForeground: NSColor

    public init(defaultForeground: NSColor = .white) {
        self.defaultForeground = defaultForeground
    }

    public func buildRuns(forRow row: Int, snapshot: TerminalFrameSnapshot) -> [TextRun] {
        guard snapshot.cols > 0, row >= 0, row < snapshot.rows else { return [] }
        guard snapshot.cells.count >= snapshot.cols * snapshot.rows else { return [] }

        let start = row * snapshot.cols
        let end = start + snapshot.cols
        let rowCells = snapshot.cells[start..<end]

        var runs: [TextRun] = []
        runs.reserveCapacity(16)

        var currentText = ""
        var currentStartCol = 0
        var currentFg = NSColor.white
        var currentBold = false

        func flushIfNeeded() {
            guard !currentText.isEmpty else { return }
            runs.append(TextRun(
                text: currentText,
                startCol: currentStartCol,
                foreground: currentFg,
                isBold: currentBold
            ))
            currentText = ""
        }

        for (offset, cell) in rowCells.enumerated() {
            let col = offset
            guard !cell.isWideTail else { continue }

            let text = cell.text
            if text.isEmpty {
                flushIfNeeded()
                continue
            }

            let sourceColor = cell.inverse ? cell.background : cell.foreground
            let fg = resolvedForeground(sourceColor)
            let bold = cell.bold

            if currentText.isEmpty {
                currentText = text
                currentStartCol = col
                currentFg = fg
                currentBold = bold
                continue
            }

            if fg == currentFg, bold == currentBold {
                currentText.append(text)
            } else {
                flushIfNeeded()
                currentText = text
                currentStartCol = col
                currentFg = fg
                currentBold = bold
            }
        }

        flushIfNeeded()
        return runs
    }

    private func resolvedForeground(_ color: TerminalColor) -> NSColor {
        if color.r == 255, color.g == 255, color.b == 255, color.a == 255 {
            return defaultForeground
        }
        return NSColor(
            red: CGFloat(color.r) / 255.0,
            green: CGFloat(color.g) / 255.0,
            blue: CGFloat(color.b) / 255.0,
            alpha: CGFloat(color.a) / 255.0
        )
    }
}
