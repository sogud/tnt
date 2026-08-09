import AppKit

final class AISessionPopoverController: NSViewController {
    private let sessions: [AIConversationSession]
    private let selectedID: UUID
    private let onSelect: (UUID) -> Void
    private let onCloseSession: (UUID) -> Void
    var onDismiss: (() -> Void)?

    init(
        sessions: [AIConversationSession],
        selectedID: UUID,
        onSelect: @escaping (UUID) -> Void,
        onCloseSession: @escaping (UUID) -> Void
    ) {
        self.sessions = sessions
        self.selectedID = selectedID
        self.onSelect = onSelect
        self.onCloseSession = onCloseSession
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let root = NSView(frame: NSRect(x: 0, y: 0, width: 280, height: 220))
        root.wantsLayer = true
        root.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 14, left: 14, bottom: 14, right: 14)
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)

        let title = NSTextField(labelWithString: "AI Sessions")
        title.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        title.textColor = .labelColor
        stack.addArrangedSubview(title)

        for session in sessions {
            stack.addArrangedSubview(row(for: session))
        }

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            stack.topAnchor.constraint(equalTo: root.topAnchor),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: root.bottomAnchor)
        ])
        view = root
    }

    override func viewDidDisappear() {
        super.viewDidDisappear()
        onDismiss?()
    }

    private func row(for session: AIConversationSession) -> NSView {
        let row = NSStackView()
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false

        let select = NSButton(title: session.id == selectedID ? "●" : "○", target: self, action: #selector(selectSession(_:)))
        select.isBordered = false
        select.tag = stableTag(for: session.id)
        select.toolTip = "Select AI session"
        select.setAccessibilityLabel("Select AI session \(session.title)")

        let label = NSTextField(labelWithString: session.title)
        label.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        label.textColor = .labelColor
        label.lineBreakMode = .byTruncatingTail

        let status = NSTextField(labelWithString: session.status.shortLabel)
        status.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
        status.textColor = .secondaryLabelColor

        let close = NSButton(title: "×", target: self, action: #selector(closeSession(_:)))
        close.isBordered = false
        close.tag = stableTag(for: session.id)
        close.toolTip = "Close AI session"
        close.setAccessibilityLabel("Close AI session \(session.title)")

        row.addArrangedSubview(select)
        row.addArrangedSubview(label)
        row.addArrangedSubview(status)
        row.addArrangedSubview(close)
        label.widthAnchor.constraint(greaterThanOrEqualToConstant: 120).isActive = true
        return row
    }

    @objc private func selectSession(_ sender: NSButton) {
        guard let id = sessionID(for: sender.tag) else { return }
        onSelect(id)
    }

    @objc private func closeSession(_ sender: NSButton) {
        guard let id = sessionID(for: sender.tag) else { return }
        onCloseSession(id)
    }

    private func stableTag(for id: UUID) -> Int {
        abs(id.uuidString.hashValue % 100_000)
    }

    private func sessionID(for tag: Int) -> UUID? {
        sessions.first { stableTag(for: $0.id) == tag }?.id
    }
}
