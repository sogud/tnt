import Foundation

public final class TerminalSession {
    public let id = UUID()
    public let queue: DispatchQueue

    public let pty: PTYController
    public let terminal: GhosttyTerminalCore
    public let outputRing: OutputRingBuffer

    public var cwd: String?
    public var title: String?

    public var onSnapshot: (@Sendable (TerminalFrameSnapshot) -> Void)?

    private var cols: Int
    private var rows: Int
    private let cellWidth: Int
    private let cellHeight: Int
    private let snapshotPublishInterval: DispatchTimeInterval
    private var snapshotPublishScheduled = false
    private var hasPendingSnapshot = false

    public init(
        initialCols: Int,
        initialRows: Int,
        cellWidth: Int,
        cellHeight: Int,
        outputRing: OutputRingBuffer = OutputRingBuffer(),
        snapshotPublishInterval: DispatchTimeInterval = .milliseconds(16)
    ) {
        self.cols = initialCols
        self.rows = initialRows
        self.cellWidth = cellWidth
        self.cellHeight = cellHeight
        self.snapshotPublishInterval = snapshotPublishInterval

        self.queue = DispatchQueue(label: "tnt.terminal.session.\(id.uuidString)", qos: .userInitiated)
        self.pty = PTYController()
        self.terminal = GhosttyTerminalCore(cols: initialCols, rows: initialRows, cellWidth: cellWidth, cellHeight: cellHeight)
        self.outputRing = outputRing

        self.pty.onRead = { [weak self] data in
            self?.handlePTYOutput(data)
        }
    }

    public func spawn(shell: String, cwd: String?, env: [String: String]) throws {
        try pty.spawn(shell: shell, cwd: cwd, env: env, initialCols: cols, initialRows: rows)
        self.cwd = cwd
    }

    public func write(text: String) {
        guard !text.isEmpty else { return }
        write(data: Data(text.utf8))
    }

    public func write(data: Data) {
        pty.write(data)
        queue.async { [weak self] in
            self?.requestSnapshotPublish(immediate: true)
        }
    }

    public func resize(cols: Int, rows: Int) {
        queue.async { [weak self] in
            guard let self else { return }
            self.cols = cols
            self.rows = rows
            self.pty.resize(cols: cols, rows: rows)
            _ = self.terminal.resize(cols: cols, rows: rows, cellWidth: self.cellWidth, cellHeight: self.cellHeight)
            self.requestSnapshotPublish(immediate: true)
        }
    }

    public func terminate() {
        pty.terminate()
    }

    private func handlePTYOutput(_ data: Data) {
        queue.async { [weak self] in
            guard let self else { return }
            self.outputRing.append(output: data)
            self.terminal.writeVT(data: data)
            self.requestSnapshotPublish(immediate: false)
        }
    }

    func ingestPTYOutputForTesting(_ data: Data) {
        handlePTYOutput(data)
    }

    private func requestSnapshotPublish(immediate: Bool) {
        hasPendingSnapshot = true

        if immediate {
            publishPendingSnapshot()
            return
        }

        guard !snapshotPublishScheduled else { return }
        snapshotPublishScheduled = true
        queue.asyncAfter(deadline: .now() + snapshotPublishInterval) { [weak self] in
            guard let self else { return }
            self.snapshotPublishScheduled = false
            self.publishPendingSnapshot()
        }
    }

    private func publishPendingSnapshot() {
        guard hasPendingSnapshot else { return }
        hasPendingSnapshot = false
        publishSnapshot()
    }

    private func publishSnapshot() {
        guard let snapshot = terminal.buildFrameSnapshot() else { return }
        onSnapshot?(snapshot)
    }
}
