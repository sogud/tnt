import AppKit
import TNTCore
import TNTRenderer

final class TerminalLayoutController: NSViewController {
    enum SplitDirection {
        case right
        case down
    }

    private let containerView = NSView(frame: .zero)
    private var rootNode: TerminalLayoutNode!
    private weak var focusedNode: TerminalPaneLayoutNode?

    var focusedSession: TerminalSession? {
        focusedNode?.pane.session
    }

    override init(nibName nibNameOrNil: NSNib.Name?, bundle nibBundleOrNil: Bundle?) {
        super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
        let initialNode = makePaneNode()
        rootNode = initialNode
        focusedNode = initialNode
    }

    convenience init() {
        self.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        containerView.wantsLayer = true
        view = containerView
        installRootView()
    }

    func startAllPanes() {
        rootNode.panes().forEach { $0.startIfNeeded() }
    }

    func focusTerminal() {
        let pane = focusedNode?.pane ?? firstPaneNode(in: rootNode)?.pane
        pane?.focus()
    }

    func toggleAIMode() {
        let pane = focusedNode?.pane ?? firstPaneNode(in: rootNode)?.pane
        pane?.toggleAIMode()
    }

    func reloadConfigDrivenUI() {
        rootNode.panes().forEach { $0.reloadConfigDrivenUI() }
    }

    func applyAppearance() {
        let theme: TerminalRenderTheme = AppAppearanceController.isDark(view.effectiveAppearance) ? .dark : .light
        containerView.layer?.backgroundColor = theme.background.cgColor
        rootNode.panes().forEach { $0.applyAppearance() }
    }

    func terminateAll() {
        rootNode.panes().forEach { $0.terminate() }
    }

    @discardableResult
    func splitFocused(_ direction: SplitDirection) -> Bool {
        guard let target = focusedNode ?? firstPaneNode(in: rootNode) else { return false }
        let newNode = makePaneNode()
        let splitNode = TerminalSplitLayoutNode(direction: direction, first: target, second: newNode)
        replace(node: target, with: splitNode)
        focusedNode = newNode
        installRootView()
        newNode.pane.startIfNeeded()
        newNode.pane.focus()
        return true
    }

    @discardableResult
    func closeFocusedPane() -> Bool {
        guard let target = focusedNode ?? firstPaneNode(in: rootNode) else { return false }
        guard let parent = target.parent else { return false }

        let sibling = parent.sibling(of: target)
        target.pane.terminate()
        replace(node: parent, with: sibling)
        focusedNode = firstPaneNode(in: sibling)
        installRootView()
        focusedNode?.pane.focus()
        return true
    }

    private func makePaneNode() -> TerminalPaneLayoutNode {
        let pane = TerminalPaneController()
        pane.onFocus = { [weak self] pane in
            self?.setFocusedPane(pane)
        }
        addChild(pane)
        return TerminalPaneLayoutNode(pane: pane)
    }

    private func setFocusedPane(_ pane: TerminalPaneController) {
        focusedNode = findPaneNode(for: pane, in: rootNode)
    }

    private func replace(node oldNode: TerminalLayoutNode, with newNode: TerminalLayoutNode) {
        if let parent = oldNode.parent {
            parent.replaceChild(oldNode, with: newNode)
        } else {
            if !oldNode.view.isDescendant(of: newNode.view) {
                oldNode.view.removeFromSuperview()
            }
            rootNode = newNode
            newNode.parent = nil
        }
    }

    private func installRootView() {
        guard isViewLoaded else { return }
        containerView.subviews.forEach { $0.removeFromSuperview() }
        let rootView = rootNode.view
        rootView.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(rootView)
        NSLayoutConstraint.activate([
            rootView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            rootView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            rootView.topAnchor.constraint(equalTo: containerView.topAnchor),
            rootView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor)
        ])
        applyAppearance()
    }

    private func firstPaneNode(in node: TerminalLayoutNode) -> TerminalPaneLayoutNode? {
        if let paneNode = node as? TerminalPaneLayoutNode {
            return paneNode
        }
        if let splitNode = node as? TerminalSplitLayoutNode {
            return firstPaneNode(in: splitNode.first) ?? firstPaneNode(in: splitNode.second)
        }
        return nil
    }

    private func findPaneNode(for pane: TerminalPaneController, in node: TerminalLayoutNode) -> TerminalPaneLayoutNode? {
        if let paneNode = node as? TerminalPaneLayoutNode {
            return paneNode.pane === pane ? paneNode : nil
        }
        if let splitNode = node as? TerminalSplitLayoutNode {
            return findPaneNode(for: pane, in: splitNode.first) ?? findPaneNode(for: pane, in: splitNode.second)
        }
        return nil
    }
}

private class TerminalLayoutNode {
    weak var parent: TerminalSplitLayoutNode?

    var view: NSView {
        fatalError("Subclasses must provide a view")
    }

    func panes() -> [TerminalPaneController] {
        []
    }
}

private final class TerminalPaneLayoutNode: TerminalLayoutNode {
    let pane: TerminalPaneController

    init(pane: TerminalPaneController) {
        self.pane = pane
    }

    override var view: NSView {
        pane.view
    }

    override func panes() -> [TerminalPaneController] {
        [pane]
    }
}

private final class TerminalSplitLayoutNode: TerminalLayoutNode {
    var first: TerminalLayoutNode
    var second: TerminalLayoutNode

    private let splitView = NSSplitView(frame: .zero)

    init(direction: TerminalLayoutController.SplitDirection, first: TerminalLayoutNode, second: TerminalLayoutNode) {
        self.first = first
        self.second = second
        super.init()

        splitView.isVertical = direction == .right
        splitView.dividerStyle = .thin
        splitView.wantsLayer = true

        first.parent = self
        second.parent = self
        splitView.addArrangedSubview(first.view)
        splitView.addArrangedSubview(second.view)
    }

    override var view: NSView {
        splitView
    }

    override func panes() -> [TerminalPaneController] {
        first.panes() + second.panes()
    }

    func sibling(of node: TerminalLayoutNode) -> TerminalLayoutNode {
        first === node ? second : first
    }

    func replaceChild(_ oldNode: TerminalLayoutNode, with newNode: TerminalLayoutNode) {
        let index: Int
        if first === oldNode {
            first = newNode
            index = 0
        } else {
            second = newNode
            index = 1
        }

        oldNode.parent = nil
        if oldNode.view.superview === splitView {
            oldNode.view.removeFromSuperview()
        }
        newNode.parent = self
        splitView.insertArrangedSubview(newNode.view, at: index)
    }
}
