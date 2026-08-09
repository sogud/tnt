import AppKit
import TNTCore
import TNTRenderer

final class TerminalPaneController: NSViewController {
    let terminalSurfaceView = TerminalSurfaceView(frame: .zero)
    private let containerView = NSView(frame: .zero)
    private let cornerDockView = TerminalCornerDockView(frame: .zero)
    private let metrics = FontMetrics.defaultMetrics()

    private(set) var session: TerminalSession?
    var onFocus: ((TerminalPaneController) -> Void)?

    override func loadView() {
        containerView.wantsLayer = true
        terminalSurfaceView.translatesAutoresizingMaskIntoConstraints = false
        cornerDockView.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(terminalSurfaceView)
        containerView.addSubview(cornerDockView)
        NSLayoutConstraint.activate([
            terminalSurfaceView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            terminalSurfaceView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            terminalSurfaceView.topAnchor.constraint(equalTo: containerView.topAnchor),
            terminalSurfaceView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
            cornerDockView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: 18),
            cornerDockView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor, constant: -14)
        ])
        view = containerView
    }

    override init(nibName nibNameOrNil: NSNib.Name?, bundle nibBundleOrNil: Bundle?) {
        super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
        terminalSurfaceView.onFocus = { [weak self] in
            guard let self else { return }
            self.onFocus?(self)
        }
        terminalSurfaceView.onAIDockStateChange = { [weak self] in
            self?.cornerDockView.refresh()
        }
        cornerDockView.stateProvider = { [weak terminalSurfaceView] in
            terminalSurfaceView?.cornerDockState() ?? TerminalCornerDockState(
                statusText: "ready",
                sessionCount: 1,
                isAIActive: false,
                isBusy: false,
                hasError: false,
                title: "New AI Session"
            )
        }
        cornerDockView.onToggleAI = { [weak self] in
            self?.toggleAIMode()
        }
        cornerDockView.onNewSession = { [weak self] in
            guard let self else { return }
            self.onFocus?(self)
            self.terminalSurfaceView.createAndSelectNewAISession(activate: true)
        }
        cornerDockView.onShowSessions = { [weak self] sourceView in
            guard let self else { return }
            self.onFocus?(self)
            self.terminalSurfaceView.showAISessionsPopover(relativeTo: sourceView)
        }
    }

    convenience init() {
        self.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func startIfNeeded() {
        guard session == nil else { return }

        view.layoutSubtreeIfNeeded()
        let grid = terminalSurfaceView.proposedGridSize(metrics: metrics)
        let session = TerminalSession(
            initialCols: max(10, grid.cols),
            initialRows: max(4, grid.rows),
            cellWidth: metrics.cellWidthPx,
            cellHeight: metrics.cellHeightPx
        )

        session.onSnapshot = { [weak self] snapshot in
            DispatchQueue.main.async {
                self?.terminalSurfaceView.updateSnapshot(snapshot)
            }
        }

        do {
            let env = ProcessInfo.processInfo.environment
            let shell = env["SHELL"] ?? "/bin/zsh"
            let cwd = env["HOME"].flatMap { $0.isEmpty ? nil : $0 } ?? FileManager.default.homeDirectoryForCurrentUser.path
            try session.spawn(shell: shell, cwd: cwd, env: env)
        } catch {
            terminalSurfaceView.showError("Failed to start shell: \(error)")
        }

        terminalSurfaceView.attach(session: session, metrics: metrics)
        self.session = session
    }

    func focus() {
        onFocus?(self)
        terminalSurfaceView.windowDidBecomeKey()
    }

    func toggleAIMode() {
        onFocus?(self)
        terminalSurfaceView.toggleAIMode()
    }

    func reloadConfigDrivenUI() {
        terminalSurfaceView.reloadAIModeConfig()
    }

    func applyAppearance() {
        terminalSurfaceView.applyAppearance()
        cornerDockView.refresh()
    }

    func terminate() {
        terminalSurfaceView.deactivateAIMode()
        session?.terminate()
        session = nil
    }
}
