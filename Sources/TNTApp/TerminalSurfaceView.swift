import AppKit
import TNTCore
import TNTRenderer

final class TerminalSurfaceView: NSView {
    private let contentInsets = NSEdgeInsets(top: 0, left: 0, bottom: 0, right: 0)

    private var session: TerminalSession?
    private var metrics: FontMetrics = .defaultMetrics()
    private var renderer: TerminalRenderer?
    private var renderTheme: TerminalRenderTheme = .dark

    var onFocus: (() -> Void)?

    private var latestSnapshot: TerminalFrameSnapshot?
    private var errorText: String?
    private var lastEffectiveGridSize: (cols: Int, rows: Int)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        applyAppearance()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        onFocus?()
        window?.makeFirstResponder(self)
        super.mouseDown(with: event)
    }

    override func becomeFirstResponder() -> Bool {
        onFocus?()
        return true
    }

    override func isAccessibilityElement() -> Bool {
        true
    }

    override func accessibilityRole() -> NSAccessibility.Role? {
        .textArea
    }

    override func accessibilityLabel() -> String? {
        "Terminal"
    }

    override func accessibilityValue() -> Any? {
        ""
    }

    override func setAccessibilityValue(_ accessibilityValue: Any?) {
        guard let text = accessibilityValue as? String, !text.isEmpty else { return }
        session?.write(text: text)
    }

    func attach(session: TerminalSession, metrics: FontMetrics) {
        self.session = session
        self.metrics = metrics
        self.renderTheme = Self.theme(for: effectiveAppearance)
        self.renderer = TerminalRenderer(metrics: metrics, theme: renderTheme)
        self.lastEffectiveGridSize = nil
        windowDidBecomeKey()
    }

    func applyAppearance() {
        renderTheme = Self.theme(for: effectiveAppearance)
        renderer?.theme = renderTheme
        layer?.backgroundColor = renderTheme.background.cgColor
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearance()
    }

    func windowDidBecomeKey() {
        window?.makeFirstResponder(self)
    }

    func updateSnapshot(_ snapshot: TerminalFrameSnapshot) {
        errorText = nil
        latestSnapshot = snapshot
        needsDisplay = true
    }

    func showError(_ message: String) {
        latestSnapshot = nil
        errorText = message
        needsDisplay = true
    }

    func proposedGridSize(metrics: FontMetrics) -> (cols: Int, rows: Int) {
        let cw = max(1, metrics.cellWidthPx)
        let ch = max(1, metrics.cellHeightPx)
        let contentRect = drawableBounds
        let cols = Int(contentRect.width) / cw
        let rows = Int(contentRect.height) / ch
        if cols <= 0 || rows <= 0 {
            return (cols: 120, rows: 34)
        }
        return (cols: cols, rows: rows)
    }

    override func layout() {
        super.layout()

        guard let session else { return }
        let grid = proposedGridSize(metrics: metrics)
        let effectiveGrid = (cols: max(10, grid.cols), rows: max(4, grid.rows))
        guard lastEffectiveGridSize?.cols != effectiveGrid.cols || lastEffectiveGridSize?.rows != effectiveGrid.rows else {
            return
        }
        lastEffectiveGridSize = effectiveGrid
        session.resize(cols: effectiveGrid.cols, rows: effectiveGrid.rows)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        ctx.setFillColor(renderTheme.background.cgColor)
        ctx.fill(bounds)

        if let errorText {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 13, weight: .regular),
                .foregroundColor: renderTheme.defaultForeground
            ]
            let str = NSAttributedString(string: errorText, attributes: attrs)
            str.draw(in: drawableBounds)
            return
        }

        guard let snapshot = latestSnapshot, let renderer else { return }
        ctx.textMatrix = .identity
        renderer.draw(snapshot: snapshot, in: drawableBounds, ctx: ctx)
    }

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "k" {
            NSApplication.shared.sendAction(
                #selector(AppDelegate.toggleAIOverlay(_:)),
                to: NSApplication.shared.delegate,
                from: self
            )
            return
        }
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "c" {
            copyVisibleTextToPasteboard()
            return
        }
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "v" {
            pasteFromPasteboard()
            return
        }
        if event.modifierFlags.contains(.control), let data = controlData(for: event) {
            session?.write(data: data)
            return
        }
        interpretKeyEvents([event])
    }

    override func insertText(_ insertString: Any) {
        guard let session else { return }
        if let string = insertString as? String {
            session.write(text: string)
        } else if let attributed = insertString as? NSAttributedString {
            session.write(text: attributed.string)
        }
    }

    override func doCommand(by selector: Selector) {
        guard let session else { return }

        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            session.write(text: "\r")
        case #selector(NSResponder.insertTab(_:)):
            session.write(text: "\t")
        case #selector(NSResponder.deleteBackward(_:)):
            session.write(data: Data([0x7f]))
        case #selector(NSResponder.deleteForward(_:)):
            session.write(text: "\u{1B}[3~")
        case #selector(NSResponder.moveLeft(_:)):
            session.write(text: "\u{1B}[D")
        case #selector(NSResponder.moveRight(_:)):
            session.write(text: "\u{1B}[C")
        case #selector(NSResponder.moveUp(_:)):
            session.write(text: "\u{1B}[A")
        case #selector(NSResponder.moveDown(_:)):
            session.write(text: "\u{1B}[B")
        case #selector(NSResponder.moveToBeginningOfLine(_:)):
            session.write(data: Data([0x01]))
        case #selector(NSResponder.moveToEndOfLine(_:)):
            session.write(data: Data([0x05]))
        case #selector(NSResponder.cancelOperation(_:)):
            session.write(data: Data([0x1b]))
        default:
            break
        }
    }

    private func controlData(for event: NSEvent) -> Data? {
        guard let scalar = event.charactersIgnoringModifiers?.unicodeScalars.first else { return nil }

        switch scalar.value {
        case 65...90:
            return Data([UInt8(scalar.value - 64)])
        case 97...122:
            return Data([UInt8(scalar.value - 96)])
        case 91:
            return Data([0x1b])
        case 92:
            return Data([0x1c])
        case 93:
            return Data([0x1d])
        case 94:
            return Data([0x1e])
        case 95:
            return Data([0x1f])
        case 63:
            return Data([0x7f])
        default:
            return nil
        }
    }

    private func pasteFromPasteboard() {
        guard let session else { return }
        let pasteboard = NSPasteboard.general
        if let str = pasteboard.string(forType: .string), !str.isEmpty {
            session.write(text: str)
        }
    }

    private func copyVisibleTextToPasteboard() {
        guard let snapshot = latestSnapshot else { return }
        let text = visibleText(from: snapshot)
        guard !text.isEmpty else { return }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    private func visibleText(from snapshot: TerminalFrameSnapshot) -> String {
        guard snapshot.cols > 0, snapshot.rows > 0 else { return "" }
        guard snapshot.cells.count >= snapshot.cols * snapshot.rows else { return "" }

        var lines: [String] = []
        lines.reserveCapacity(snapshot.rows)

        for row in 0..<snapshot.rows {
            let start = row * snapshot.cols
            let end = start + snapshot.cols
            var line = ""
            for cell in snapshot.cells[start..<end] {
                if cell.isWideTail {
                    continue
                }
                line.append(cell.isEmpty ? " " : cell.text)
            }
            lines.append(trimTrailingSpaces(line))
        }

        while lines.last?.isEmpty == true {
            lines.removeLast()
        }
        return lines.joined(separator: "\n")
    }

    private func trimTrailingSpaces(_ line: String) -> String {
        var end = line.endIndex
        while end > line.startIndex {
            let previous = line.index(before: end)
            guard line[previous] == " " || line[previous] == "\t" else { break }
            end = previous
        }
        return String(line[..<end])
    }

    private var drawableBounds: NSRect {
        bounds.insetBy(
            dx: contentInsets.left,
            dy: 0
        ).insetBy(
            dx: 0,
            dy: 0
        ).with(
            topInset: contentInsets.top,
            bottomInset: contentInsets.bottom
        )
    }

    private static func theme(for appearance: NSAppearance?) -> TerminalRenderTheme {
        AppAppearanceController.isDark(appearance) ? .dark : .light
    }
}

private extension NSRect {
    func with(topInset: CGFloat, bottomInset: CGFloat) -> NSRect {
        NSRect(
            x: origin.x,
            y: origin.y + bottomInset,
            width: width,
            height: max(0, height - topInset - bottomInset)
        )
    }
}
