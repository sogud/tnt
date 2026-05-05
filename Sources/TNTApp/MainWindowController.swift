import AppKit
import TNTCore
import TNTRenderer

final class MainWindowController: NSWindowController {
    private let container = NSView(frame: .zero)
    private let terminalLayoutController = TerminalLayoutController()

    var onClose: ((MainWindowController) -> Void)?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 960, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "TNT"
        window.isReleasedWhenClosed = false
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.toolbarStyle = .unifiedCompact
        window.backgroundColor = Self.terminalTheme(for: window.effectiveAppearance).background
        window.minSize = NSSize(width: 720, height: 440)
        window.tabbingMode = .preferred
        window.tabbingIdentifier = "TNT.TerminalWindow"

        super.init(window: window)
        window.delegate = self
        setupContent()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appearanceDidChange(_:)),
            name: AppAppearanceController.didChangeNotification,
            object: nil
        )
    }

    deinit {
        shutdown()
        NotificationCenter.default.removeObserver(self)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.makeKeyAndOrderFront(sender)
        window?.contentView?.layoutSubtreeIfNeeded()
        terminalLayoutController.startAllPanes()
        terminalLayoutController.focusTerminal()
    }

    func toggleAIMode() {
        terminalLayoutController.toggleAIMode()
    }

    func splitFocusedPaneRight() {
        terminalLayoutController.splitFocused(.right)
    }

    func splitFocusedPaneDown() {
        terminalLayoutController.splitFocused(.down)
    }

    func closeFocusedPaneOrWindow() {
        if terminalLayoutController.closeFocusedPane() {
            return
        }
        window?.performClose(nil)
    }

    func reloadConfigDrivenUI() {
        terminalLayoutController.reloadConfigDrivenUI()
    }

    func shutdown() {
        terminalLayoutController.terminateAll()
    }

    private func setupContent() {
        guard let window else { return }

        container.translatesAutoresizingMaskIntoConstraints = false
        container.wantsLayer = true
        window.contentView = container

        terminalLayoutController.view.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(terminalLayoutController.view)

        NSLayoutConstraint.activate([
            terminalLayoutController.view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            terminalLayoutController.view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            terminalLayoutController.view.topAnchor.constraint(equalTo: container.topAnchor),
            terminalLayoutController.view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        applyAppearance()
    }

    private func applyAppearance() {
        let theme = Self.terminalTheme(for: window?.effectiveAppearance)
        window?.backgroundColor = theme.background
        container.layer?.backgroundColor = theme.background.cgColor
        terminalLayoutController.applyAppearance()
    }

    @objc private func appearanceDidChange(_ notification: Notification) {
        applyAppearance()
    }

    private static func terminalTheme(for appearance: NSAppearance?) -> TerminalRenderTheme {
        AppAppearanceController.isDark(appearance) ? .dark : .light
    }
}

extension MainWindowController: NSWindowDelegate {
    func windowDidBecomeKey(_ notification: Notification) {
        terminalLayoutController.focusTerminal()
    }

    func windowDidBecomeMain(_ notification: Notification) {
        terminalLayoutController.focusTerminal()
    }

    func windowWillClose(_ notification: Notification) {
        shutdown()
        onClose?(self)
    }
}
