import AppKit
import TNTCore

public struct TextRun {
    public let text: String
    public let startCol: Int
    public let foreground: NSColor
    public let isBold: Bool
}

public final class TextRunBuilder {
    public init() {}

    public func buildRuns(forRow row: Int, snapshot: TerminalFrameSnapshot) -> [TextRun] {
        guard snapshot.cols > 0, row >= 0, row < snapshot.rows else { return [] }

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

            let fg = NSColor(
                red: CGFloat(cell.foreground.r) / 255.0,
                green: CGFloat(cell.foreground.g) / 255.0,
                blue: CGFloat(cell.foreground.b) / 255.0,
                alpha: CGFloat(cell.foreground.a) / 255.0
            )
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
}

