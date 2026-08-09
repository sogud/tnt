import AppKit

struct TerminalCornerDockState {
    var statusText: String
    var sessionCount: Int
    var isAIActive: Bool
    var isBusy: Bool
    var hasError: Bool
    var title: String
}

final class TerminalCornerDockView: NSView {
    var stateProvider: (() -> TerminalCornerDockState)?
    var onToggleAI: (() -> Void)?
    var onNewSession: (() -> Void)?
    var onShowSessions: ((NSView) -> Void)?

    private let stack = NSStackView()
    private let statusButton = NSButton()
    private let statusLabel = NSTextField(labelWithString: "")
    private let sessionsButton = NSButton()
    private let newSessionButton = NSButton()
    private let aiButton = NSButton()
    private var trackingAreaRef: NSTrackingArea?
    private var isHovering = false
    private var isKeyboardExpanded = false

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupView()
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func becomeFirstResponder() -> Bool {
        isKeyboardExpanded = true
        refresh()
        return true
    }

    override func resignFirstResponder() -> Bool {
        isKeyboardExpanded = false
        refresh()
        return true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let trackingAreaRef {
            removeTrackingArea(trackingAreaRef)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        trackingAreaRef = area
        addTrackingArea(area)
    }

    override func mouseEntered(with event: NSEvent) {
        isHovering = true
        refresh()
    }

    override func mouseExited(with event: NSEvent) {
        isHovering = false
        refresh()
    }

    func refresh() {
        let state = stateProvider?() ?? TerminalCornerDockState(
            statusText: "ready",
            sessionCount: 1,
            isAIActive: false,
            isBusy: false,
            hasError: false,
            title: "New AI Session"
        )
        let expanded = isHovering || isKeyboardExpanded || state.isAIActive || state.isBusy || state.hasError
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.backgroundColor = expanded ? NSColor.controlBackgroundColor.withAlphaComponent(0.72).cgColor : NSColor.clear.cgColor

        statusLabel.stringValue = state.statusText
        statusLabel.isHidden = !expanded
        sessionsButton.title = "\(max(1, state.sessionCount))"
        sessionsButton.isHidden = !expanded
        newSessionButton.isHidden = !expanded
        aiButton.isHidden = !expanded

        let tint = state.hasError ? NSColor.systemRed : state.isBusy ? NSColor.systemOrange : NSColor.labelColor
        let alpha: CGFloat = expanded ? 0.72 : 0.42
        [statusButton, sessionsButton, newSessionButton, aiButton].forEach { button in
            button.contentTintColor = tint.withAlphaComponent(alpha)
        }
        statusLabel.textColor = NSColor.labelColor.withAlphaComponent(expanded ? 0.56 : 0.0)
        needsLayout = true
    }

    private func setupView() {
        wantsLayer = true
        translatesAutoresizingMaskIntoConstraints = false

        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        configureButton(statusButton, symbol: "circle.fill", label: "AI status", action: #selector(toggleAI))
        configureButton(sessionsButton, symbol: "bubble.left.and.bubble.right", label: "AI sessions", action: #selector(showSessions))
        configureButton(newSessionButton, symbol: "plus", label: "New AI session", action: #selector(newSession))
        configureButton(aiButton, symbol: "sparkles", label: "Open AI Mode", action: #selector(toggleAI))

        statusLabel.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        statusLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        statusLabel.toolTip = "AI status"
        statusLabel.isSelectable = false

        stack.addArrangedSubview(statusButton)
        stack.addArrangedSubview(statusLabel)
        stack.addArrangedSubview(sessionsButton)
        stack.addArrangedSubview(newSessionButton)
        stack.addArrangedSubview(aiButton)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            heightAnchor.constraint(greaterThanOrEqualToConstant: 28)
        ])
    }

    private func configureButton(_ button: NSButton, symbol: String, label: String, action: Selector) {
        button.title = ""
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        button.imageScaling = .scaleProportionallyDown
        button.isBordered = false
        button.bezelStyle = .regularSquare
        button.target = self
        button.action = action
        button.toolTip = label
        button.setAccessibilityLabel(label)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.refusesFirstResponder = false
        button.widthAnchor.constraint(equalToConstant: 28).isActive = true
        button.heightAnchor.constraint(equalToConstant: 28).isActive = true
    }

    @objc private func toggleAI() {
        window?.makeFirstResponder(self)
        onToggleAI?()
    }

    @objc private func newSession() {
        window?.makeFirstResponder(self)
        onNewSession?()
    }

    @objc private func showSessions() {
        window?.makeFirstResponder(self)
        onShowSessions?(sessionsButton)
    }
}
