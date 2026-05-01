import AppKit

final class AIPlaceholderOverlay: NSView {
    var onEscape: (() -> Void)?

    private let label = NSTextField(labelWithString: "AI Mode (coming soon)")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor(calibratedWhite: 0.02, alpha: 0.92).cgColor

        label.font = .systemFont(ofSize: 18, weight: .semibold)
        label.textColor = NSColor(calibratedWhite: 0.9, alpha: 1)
        label.translatesAutoresizingMaskIntoConstraints = false

        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Esc
            onEscape?()
        } else {
            super.keyDown(with: event)
        }
    }
}

