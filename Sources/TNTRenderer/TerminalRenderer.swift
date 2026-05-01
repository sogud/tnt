import AppKit
import CoreText
import TNTCore

public final class TerminalRenderer {
    private let metrics: FontMetrics
    private let runBuilder = TextRunBuilder()

    public init(metrics: FontMetrics) {
        self.metrics = metrics
    }

    public func draw(snapshot: TerminalFrameSnapshot, in rect: CGRect, ctx: CGContext) {
        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fill(rect)

        drawCellBackgrounds(snapshot: snapshot, in: rect, ctx: ctx)
        drawText(snapshot: snapshot, in: rect, ctx: ctx)
        drawCursor(snapshot: snapshot, in: rect, ctx: ctx)
    }

    private func drawCellBackgrounds(snapshot: TerminalFrameSnapshot, in rect: CGRect, ctx: CGContext) {
        let cols = max(0, snapshot.cols)
        let rows = max(0, snapshot.rows)
        guard cols > 0, rows > 0 else { return }

        let cw = CGFloat(metrics.cellWidthPx)
        let ch = CGFloat(metrics.cellHeightPx)

        for row in 0..<rows {
            let rowStart = row * cols
            for col in 0..<cols {
                let cell = snapshot.cells[rowStart + col]
                let bg = cell.background
                if bg.r == 0, bg.g == 0, bg.b == 0, bg.a == 255 {
                    continue
                }

                let color = NSColor(
                    red: CGFloat(bg.r) / 255.0,
                    green: CGFloat(bg.g) / 255.0,
                    blue: CGFloat(bg.b) / 255.0,
                    alpha: CGFloat(bg.a) / 255.0
                )
                ctx.setFillColor(color.cgColor)

                let x = rect.minX + CGFloat(col) * cw
                let y = rect.maxY - CGFloat(row + 1) * ch
                ctx.fill(CGRect(x: x, y: y, width: cw, height: ch))
            }
        }
    }

    private func drawText(snapshot: TerminalFrameSnapshot, in rect: CGRect, ctx: CGContext) {
        let cols = max(0, snapshot.cols)
        let rows = max(0, snapshot.rows)
        guard cols > 0, rows > 0 else { return }

        let cw = CGFloat(metrics.cellWidthPx)
        let ch = CGFloat(metrics.cellHeightPx)

        for row in 0..<rows {
            let runs = runBuilder.buildRuns(forRow: row, snapshot: snapshot)
            guard !runs.isEmpty else { continue }

            let baselineY = rect.maxY - CGFloat(row) * ch - metrics.baselineOffsetPx
            for run in runs {
                let font: NSFont
                if run.isBold {
                    font = NSFont.monospacedSystemFont(ofSize: metrics.font.pointSize, weight: .semibold)
                } else {
                    font = metrics.font
                }

                let attributes: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: run.foreground
                ]
                let attributed = NSAttributedString(string: run.text, attributes: attributes)
                let line = CTLineCreateWithAttributedString(attributed)

                let x = rect.minX + CGFloat(run.startCol) * cw
                ctx.textPosition = CGPoint(x: x, y: baselineY)
                CTLineDraw(line, ctx)
            }
        }
    }

    private func drawCursor(snapshot: TerminalFrameSnapshot, in rect: CGRect, ctx: CGContext) {
        guard snapshot.cursorVisible else { return }

        let cols = max(0, snapshot.cols)
        let rows = max(0, snapshot.rows)
        guard cols > 0, rows > 0 else { return }

        let cx = snapshot.cursorX
        let cy = snapshot.cursorY
        guard cx >= 0, cy >= 0, cx < cols, cy < rows else { return }

        let cw = CGFloat(metrics.cellWidthPx)
        let ch = CGFloat(metrics.cellHeightPx)

        let x = rect.minX + CGFloat(cx) * cw
        let y = rect.maxY - CGFloat(cy + 1) * ch
        let cursorRect = CGRect(x: x, y: y, width: cw, height: ch)

        ctx.setStrokeColor(NSColor(calibratedWhite: 0.85, alpha: 0.8).cgColor)
        ctx.setLineWidth(1)
        ctx.stroke(cursorRect.insetBy(dx: 0.5, dy: 0.5))
    }
}
