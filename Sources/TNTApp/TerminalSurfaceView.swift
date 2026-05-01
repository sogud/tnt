import AppKit
import TNTCore
import TNTRenderer

final class TerminalSurfaceView: NSView {
    private var session: TerminalSession?
    private var metrics: FontMetrics = .defaultMetrics()
    private var renderer: TerminalRenderer?

    private var latestSnapshot: TerminalFrameSnapshot?
    private var errorText: String?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    func attach(session: TerminalSession, metrics: FontMetrics) {
        self.session = session
        self.metrics = metrics
        self.renderer = TerminalRenderer(metrics: metrics)
        windowDidBecomeKey()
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
        let cols = Int(bounds.width) / cw
        let rows = Int(bounds.height) / ch
        if cols <= 0 || rows <= 0 {
            return (cols: 120, rows: 34)
        }
        return (cols: cols, rows: rows)
    }

    override func layout() {
        super.layout()

        guard let session else { return }
        let grid = proposedGridSize(metrics: metrics)
        session.resize(cols: max(10, grid.cols), rows: max(4, grid.rows))
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        ctx.setFillColor(NSColor.black.cgColor)
        ctx.fill(bounds)

        if let errorText {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 13, weight: .regular),
                .foregroundColor: NSColor(calibratedWhite: 0.85, alpha: 1)
            ]
            let str = NSAttributedString(string: errorText, attributes: attrs)
            str.draw(in: bounds.insetBy(dx: 12, dy: 12))
            return
        }

        guard let snapshot = latestSnapshot, let renderer else { return }
        ctx.textMatrix = .identity
        renderer.draw(snapshot: snapshot, in: bounds, ctx: ctx)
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
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "v" {
            pasteFromPasteboard()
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
            session.write(text: "\n")
        case #selector(NSResponder.deleteBackward(_:)):
            session.write(data: Data([0x7f]))
        case #selector(NSResponder.moveLeft(_:)):
            session.write(text: "\u{1B}[D")
        case #selector(NSResponder.moveRight(_:)):
            session.write(text: "\u{1B}[C")
        case #selector(NSResponder.moveUp(_:)):
            session.write(text: "\u{1B}[A")
        case #selector(NSResponder.moveDown(_:)):
            session.write(text: "\u{1B}[B")
        default:
            break
        }
    }

    private func pasteFromPasteboard() {
        guard let session else { return }
        let pasteboard = NSPasteboard.general
        if let str = pasteboard.string(forType: .string), !str.isEmpty {
            session.write(text: str)
        }
    }
}
