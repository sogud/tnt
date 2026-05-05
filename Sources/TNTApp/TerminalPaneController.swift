import AppKit
import TNTCore
import TNTRenderer

final class TerminalPaneController: NSViewController {
    let terminalSurfaceView = TerminalSurfaceView(frame: .zero)
    private let metrics = FontMetrics.defaultMetrics()

    private(set) var session: TerminalSession?
    var onFocus: ((TerminalPaneController) -> Void)?

    override func loadView() {
        view = terminalSurfaceView
    }

    override init(nibName nibNameOrNil: NSNib.Name?, bundle nibBundleOrNil: Bundle?) {
        super.init(nibName: nibNameOrNil, bundle: nibBundleOrNil)
        terminalSurfaceView.onFocus = { [weak self] in
            guard let self else { return }
            self.onFocus?(self)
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
    }

    func terminate() {
        terminalSurfaceView.deactivateAIMode()
        session?.terminate()
        session = nil
    }
}
