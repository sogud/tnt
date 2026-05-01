import AppKit
import TNTCore
import TNTRenderer

final class MainWindowController: NSWindowController {
    private let terminalSurfaceView = TerminalSurfaceView(frame: .zero)
    private let topBar = MinimalTopBar()
    private let bottomBar = BottomHintBar()

    private let aiOverlay = AIOverlay()

    private var terminalSession: TerminalSession?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 960, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "TNT"
        window.isReleasedWhenClosed = false

        super.init(window: window)
        setupContent()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.makeKeyAndOrderFront(sender)
        window?.contentView?.layoutSubtreeIfNeeded()
        terminalSurfaceView.windowDidBecomeKey()
        startSessionIfNeeded()
    }

    func toggleAIOverlay() {
        aiOverlay.isHidden.toggle()
        if aiOverlay.isHidden {
            aiOverlay.deactivate()
            terminalSurfaceView.windowDidBecomeKey()
        } else {
            aiOverlay.activate(session: terminalSession)
            aiOverlay.focusPrompt()
        }
    }

    private func setupContent() {
        guard let window else { return }

        let container = NSView(frame: .zero)
        container.translatesAutoresizingMaskIntoConstraints = false
        window.contentView = container

        topBar.translatesAutoresizingMaskIntoConstraints = false
        terminalSurfaceView.translatesAutoresizingMaskIntoConstraints = false
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        aiOverlay.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(topBar)
        container.addSubview(terminalSurfaceView)
        container.addSubview(bottomBar)
        container.addSubview(aiOverlay)

        NSLayoutConstraint.activate([
            topBar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            topBar.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            topBar.topAnchor.constraint(equalTo: container.topAnchor),

            bottomBar.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: container.bottomAnchor),

            terminalSurfaceView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            terminalSurfaceView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            terminalSurfaceView.topAnchor.constraint(equalTo: topBar.bottomAnchor),
            terminalSurfaceView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),

            aiOverlay.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            aiOverlay.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            aiOverlay.topAnchor.constraint(equalTo: topBar.bottomAnchor),
            aiOverlay.bottomAnchor.constraint(equalTo: bottomBar.topAnchor)
        ])

        aiOverlay.isHidden = true
        aiOverlay.onDismiss = { [weak self] in
            self?.aiOverlay.isHidden = true
            self?.aiOverlay.deactivate()
            self?.terminalSurfaceView.windowDidBecomeKey()
        }
        aiOverlay.onToggle = { [weak self] in
            self?.toggleAIOverlay()
        }
    }

    private func startSessionIfNeeded() {
        guard terminalSession == nil else { return }

        let metrics = FontMetrics.defaultMetrics()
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
            try session.spawn(shell: shell, cwd: nil, env: env)
        } catch {
            terminalSurfaceView.showError("Failed to start shell: \(error)")
        }

        terminalSurfaceView.attach(session: session, metrics: metrics)
        terminalSession = session
    }
}
