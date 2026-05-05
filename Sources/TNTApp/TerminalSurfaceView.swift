import AppKit
import CoreText
import TNTACP
import TNTConfig
import TNTCore
import TNTRenderer
import TNTSafety

private enum TerminalAIModeStatus: Equatable {
    case idle
    case starting
    case thinking
    case typing
    case tool(String)
    case waitingForPermission
    case failed(String)
    case done

    var line: String? {
        switch self {
        case .idle:
            return nil
        case .starting:
            return "codex starting..."
        case .thinking:
            return "codex thinking..."
        case .typing:
            return "codex typing..."
        case .tool(let title):
            return "codex running \(title)..."
        case .waitingForPermission:
            return "codex waiting for approval..."
        case .failed(let message):
            return "codex failed: \(message)"
        case .done:
            return "codex done"
        }
    }

    var isBusy: Bool {
        switch self {
        case .starting, .thinking, .typing, .tool, .waitingForPermission:
            return true
        case .idle, .failed, .done:
            return false
        }
    }
}

private enum TerminalAIModeState {
    case inactive
    case active
}

final class TerminalSurfaceView: NSView, NSTextInputClient {
    private let contentInsets = NSEdgeInsets(top: 6, left: 18, bottom: 12, right: 18)

    private var session: TerminalSession?
    private var metrics: FontMetrics = .defaultMetrics()
    private var renderer: TerminalRenderer?
    private var renderTheme: TerminalRenderTheme = .dark

    var onFocus: (() -> Void)?

    private var latestSnapshot: TerminalFrameSnapshot?
    private var errorText: String?
    private var lastEffectiveGridSize: (cols: Int, rows: Int)?

    private var aiModeState: TerminalAIModeState = .inactive
    private let aiConversation = AIConversationModel()
    private var aiMarkedText = ""
    private var aiStatus: TerminalAIModeStatus = .idle
    private var configResult = TNTConfigLoader.LoadResult(config: nil, diagnostics: TNTConfigDiagnostics())
    private var registry = AgentRegistry(agents: [])
    private var backend: ACPAgentBackend?
    private var streamTask: Task<Void, Never>?
    private var activeAgentKey: String?
    private var aiSpinnerTimer: Timer?
    private var aiSpinnerIndex = 0
    private var aiContextLine = ""
    private let aiSpinnerFrames = ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"]

    private var aiDraft: String {
        get { aiConversation.draft }
        set { aiConversation.draft = newValue }
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        applyAppearance()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func mouseDown(with event: NSEvent) {
        onFocus?()
        window?.makeFirstResponder(self)
        super.mouseDown(with: event)
    }

    override func becomeFirstResponder() -> Bool {
        onFocus?()
        return true
    }

    override func isAccessibilityElement() -> Bool {
        true
    }

    override func accessibilityRole() -> NSAccessibility.Role? {
        .textArea
    }

    override func accessibilityLabel() -> String? {
        "Terminal"
    }

    override func accessibilityValue() -> Any? {
        ""
    }

    override func setAccessibilityValue(_ accessibilityValue: Any?) {
        guard let text = accessibilityValue as? String, !text.isEmpty else { return }
        writeToTerminal(text: text)
    }

    func attach(session: TerminalSession, metrics: FontMetrics) {
        self.session = session
        self.metrics = metrics
        self.renderTheme = Self.theme(for: effectiveAppearance)
        self.renderer = TerminalRenderer(metrics: metrics, theme: renderTheme)
        self.lastEffectiveGridSize = nil
        windowDidBecomeKey()
    }

    func applyAppearance() {
        renderTheme = Self.theme(for: effectiveAppearance)
        renderer?.theme = renderTheme
        layer?.backgroundColor = renderTheme.background.cgColor
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearance()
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

    func toggleAIMode() {
        if aiModeState == .active {
            exitAIModeToShell()
        } else {
            activateAIMode()
        }
    }

    func activateAIMode() {
        aiModeState = .active
        aiMarkedText = ""
        reloadAIModeConfig()
        window?.makeFirstResponder(self)
        needsDisplay = true
    }

    func deactivateAIMode() {
        aiModeState = .inactive
        aiConversation.reset()
        aiMarkedText = ""
        aiStatus = .idle
        stopAISpinner()
        streamTask?.cancel()
        streamTask = nil
        backend?.end()
        backend = nil
        activeAgentKey = nil
        needsDisplay = true
    }

    private func exitAIModeToShell() {
        aiMarkedText = ""
        aiModeState = .inactive
        needsDisplay = true
    }

    func reloadAIModeConfig() {
        configResult = TNTConfigLoader.load()
        if let cfg = configResult.config {
            registry = AgentRegistry(agents: cfg.agents)
        } else {
            registry = AgentRegistry(agents: [])
        }
    }

    func proposedGridSize(metrics: FontMetrics) -> (cols: Int, rows: Int) {
        let cw = max(1, metrics.cellWidthPx)
        let ch = max(1, metrics.cellHeightPx)
        let contentRect = drawableBounds
        let cols = Int(contentRect.width) / cw
        let rows = Int(contentRect.height) / ch
        if cols <= 0 || rows <= 0 {
            return (cols: 120, rows: 34)
        }
        return (cols: cols, rows: rows)
    }

    override func layout() {
        super.layout()

        guard let session else { return }
        let grid = proposedGridSize(metrics: metrics)
        let effectiveGrid = (cols: max(10, grid.cols), rows: max(4, grid.rows))
        guard lastEffectiveGridSize?.cols != effectiveGrid.cols || lastEffectiveGridSize?.rows != effectiveGrid.rows else {
            return
        }
        lastEffectiveGridSize = effectiveGrid
        session.resize(cols: effectiveGrid.cols, rows: effectiveGrid.rows)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        ctx.setFillColor(renderTheme.background.cgColor)
        ctx.fill(bounds)

        if let errorText {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 13, weight: .regular),
                .foregroundColor: renderTheme.defaultForeground
            ]
            let str = NSAttributedString(string: errorText, attributes: attrs)
            str.draw(in: drawableBounds)
            return
        }

        if aiModeState == .active {
            let grid = aiGridSize()
            drawAIAlternateScreen(cols: grid.cols, rows: grid.rows, in: drawableBounds, ctx: ctx)
            return
        }

        guard let snapshot = latestSnapshot, let renderer else { return }
        ctx.textMatrix = .identity
        renderer.draw(snapshot: snapshot, in: drawableBounds, ctx: ctx)
    }

    override func keyDown(with event: NSEvent) {
        if KeyboardShortcut.configuredAIMode().matches(event) {
            toggleAIMode()
            return
        }
        if aiModeState == .active {
            if event.keyCode == 53 {
                exitAIModeToShell()
                return
            }
            if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "v" {
                pasteIntoAIDraft()
                return
            }
            interpretKeyEvents([event])
            return
        }
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "c" {
            copyVisibleTextToPasteboard()
            return
        }
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "v" {
            pasteFromPasteboard()
            return
        }
        if event.modifierFlags.contains(.control), let data = controlData(for: event) {
            writeToTerminal(data: data)
            return
        }
        interpretKeyEvents([event])
    }

    override func insertText(_ insertString: Any) {
        if aiModeState == .active {
            if let string = insertString as? String {
                aiMarkedText = ""
                aiDraft.append(string)
            } else if let attributed = insertString as? NSAttributedString {
                aiMarkedText = ""
                aiDraft.append(attributed.string)
            }
            needsDisplay = true
            return
        }
        guard let session else { return }
        if let string = insertString as? String {
            hidePassiveAIMode()
            session.write(text: string)
        } else if let attributed = insertString as? NSAttributedString {
            hidePassiveAIMode()
            session.write(text: attributed.string)
        }
    }

    override func doCommand(by selector: Selector) {
        if aiModeState == .active {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                submitAIPrompt()
            case #selector(NSResponder.insertTab(_:)):
                aiDraft.append("\t")
                needsDisplay = true
            case #selector(NSResponder.deleteBackward(_:)):
                if !aiMarkedText.isEmpty {
                    aiMarkedText = ""
                    needsDisplay = true
                } else if !aiDraft.isEmpty {
                    aiDraft.removeLast()
                    needsDisplay = true
                }
            case #selector(NSResponder.cancelOperation(_:)):
                exitAIModeToShell()
            default:
                break
            }
            return
        }
        guard let session else { return }

        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            hidePassiveAIMode()
            session.write(text: "\r")
        case #selector(NSResponder.insertTab(_:)):
            hidePassiveAIMode()
            session.write(text: "\t")
        case #selector(NSResponder.deleteBackward(_:)):
            hidePassiveAIMode()
            session.write(data: Data([0x7f]))
        case #selector(NSResponder.deleteForward(_:)):
            hidePassiveAIMode()
            session.write(text: "\u{1B}[3~")
        case #selector(NSResponder.moveLeft(_:)):
            hidePassiveAIMode()
            session.write(text: "\u{1B}[D")
        case #selector(NSResponder.moveRight(_:)):
            hidePassiveAIMode()
            session.write(text: "\u{1B}[C")
        case #selector(NSResponder.moveUp(_:)):
            hidePassiveAIMode()
            session.write(text: "\u{1B}[A")
        case #selector(NSResponder.moveDown(_:)):
            hidePassiveAIMode()
            session.write(text: "\u{1B}[B")
        case #selector(NSResponder.moveToBeginningOfLine(_:)):
            hidePassiveAIMode()
            session.write(data: Data([0x01]))
        case #selector(NSResponder.moveToEndOfLine(_:)):
            hidePassiveAIMode()
            session.write(data: Data([0x05]))
        case #selector(NSResponder.cancelOperation(_:)):
            hidePassiveAIMode()
            session.write(data: Data([0x1b]))
        default:
            break
        }
    }

    private func drawAIMode(snapshot: TerminalFrameSnapshot, in rect: CGRect, ctx: CGContext) {
        drawAIAlternateScreen(cols: snapshot.cols, rows: snapshot.rows, in: rect, ctx: ctx)
    }

    private func aiHeaderText() -> String {
        let spinner = aiStatus.isBusy ? " \(aiSpinnerFrames[aiSpinnerIndex % aiSpinnerFrames.count])" : ""
        switch aiStatus {
        case .idle:
            return "ready"
        case .starting:
            return "starting\(spinner)"
        case .thinking:
            return "thinking\(spinner)"
        case .typing:
            return "typing\(spinner)"
        case .tool(let title):
            return "running \(title)\(spinner)"
        case .waitingForPermission:
            return "waiting for approval\(spinner)"
        case .failed(let message):
            return "failed: \(message)"
        case .done:
            return "done"
        }
    }

    private func colorForAIStatus() -> NSColor {
        if case .failed = aiStatus {
            return NSColor.systemRed
        }
        return renderTheme.defaultForeground.withAlphaComponent(0.58)
    }

    private func aiGridSize() -> (cols: Int, rows: Int) {
        if let snapshot = latestSnapshot, snapshot.cols > 0, snapshot.rows > 0 {
            return (snapshot.cols, snapshot.rows)
        }
        return proposedGridSize(metrics: metrics)
    }

    private func drawAIAlternateScreen(cols: Int, rows: Int, in rect: CGRect, ctx: CGContext) {
        guard cols > 0, rows > 0 else { return }

        let contentCol = 0
        let bodyCol = 0
        let promptCol = 0
        let promptRow = max(0, rows - 1)
        let status = "codex  \(aiHeaderText())"
        let width = min(96, max(12, cols - bodyCol))

        drawTerminalLine(String(status.prefix(cols)), col: contentCol, row: 0, in: rect, ctx: ctx, color: colorForAIStatus())
        if !aiContextLine.isEmpty {
            let context = String(aiContextLine.prefix(max(0, cols - status.count - 2)))
            let contextCol = max(status.count + 2, cols - AIInlineLayout.displayWidth(of: context))
            drawTerminalLine(context, col: min(contextCol, max(0, cols - context.count)), row: 0, in: rect, ctx: ctx, color: renderTheme.defaultForeground.withAlphaComponent(0.36))
        }

        let lines = aiConversationLines(width: width)
        let availableRows = max(0, rows - 4)
        let visibleLines = lines.count > availableRows ? Array(lines.suffix(availableRows)) : lines
        var row = 2
        for line in visibleLines where row < promptRow - 1 {
            drawTerminalLine(line.text, col: line.col, row: row, in: rect, ctx: ctx, color: line.color)
            row += 1
        }

        let prompt = "› " + aiDraft + aiMarkedText
        let promptLines = AIInlineLayout.wrap(prompt, width: max(1, cols - promptCol))
        let promptText = promptLines.last ?? "› "
        drawTerminalLine(promptText, col: promptCol, row: promptRow, in: rect, ctx: ctx, color: renderTheme.defaultForeground)
        let cursorCol = min(cols - 1, promptCol + promptText.count)
        drawAICursor(col: cursorCol, row: promptRow, cols: cols, rows: rows, in: rect, ctx: ctx)
    }

    private func aiConversationLines(width: Int) -> [(text: String, col: Int, color: NSColor)] {
        let bodyCol = 0
        var lines: [(text: String, col: Int, color: NSColor)] = []
        let visible = aiConversation.visibleTurns(maxTurns: 10)
        if visible.hiddenCount > 0 {
            lines.append(("… \(visible.hiddenCount) earlier messages", 0, renderTheme.defaultForeground.withAlphaComponent(0.36)))
            lines.append(("", 0, renderTheme.defaultForeground))
        }
        for turn in visible.turns {
            let wrappedLines = AIInlineLayout.wrap(turn.text, width: width)
            let color = turn.role == .user
                ? renderTheme.defaultForeground.withAlphaComponent(0.62)
                : renderTheme.defaultForeground
            for wrapped in wrappedLines {
                lines.append((wrapped, bodyCol, color))
            }
            lines.append(("", 0, renderTheme.defaultForeground))
        }
        if lines.last?.text.isEmpty == true {
            lines.removeLast()
        }
        return lines
    }

    private func wrapTerminalText(_ text: String, width: Int) -> [String] {
        guard text.count > width else { return [text] }
        var lines: [String] = []
        var remaining = text
        while !remaining.isEmpty {
            let end = remaining.index(remaining.startIndex, offsetBy: min(width, remaining.count))
            lines.append(String(remaining[..<end]))
            remaining = String(remaining[end...])
        }
        return lines
    }

    private func drawTerminalLine(_ text: String, col: Int, row: Int, in rect: CGRect, ctx: CGContext, color: NSColor) {
        guard !text.isEmpty else { return }
        let cw = CGFloat(metrics.cellWidthPx)
        let ch = CGFloat(metrics.cellHeightPx)
        let baselineY = rect.maxY - CGFloat(row) * ch - metrics.baselineOffsetPx
        let attributes: [NSAttributedString.Key: Any] = [
            .font: metrics.font,
            .foregroundColor: color
        ]
        let attributed = NSAttributedString(string: text, attributes: attributes)
        let line = CTLineCreateWithAttributedString(attributed)
        ctx.textPosition = CGPoint(x: rect.minX + CGFloat(col) * cw, y: baselineY)
        CTLineDraw(line, ctx)
    }

    private func drawAICursor(col: Int, row: Int, cols: Int, rows: Int, in rect: CGRect, ctx: CGContext) {
        guard row >= 0, row < rows else { return }
        let safeCol = max(0, min(cols - 1, col))
        let cw = CGFloat(metrics.cellWidthPx)
        let ch = CGFloat(metrics.cellHeightPx)
        let cursorRect = CGRect(
            x: rect.minX + CGFloat(safeCol) * cw,
            y: rect.maxY - CGFloat(row + 1) * ch + max(1, ch * 0.12),
            width: 2,
            height: max(1, ch * 0.76)
        )
        ctx.setFillColor(renderTheme.cursor.cgColor)
        ctx.fill(cursorRect)
    }

    private func pasteIntoAIDraft() {
        guard let str = NSPasteboard.general.string(forType: .string), !str.isEmpty else { return }
        aiMarkedText = ""
        aiDraft.append(str)
        needsDisplay = true
    }

    private func submitAIPrompt() {
        let prompt = aiDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        aiDraft = ""
        aiMarkedText = ""

        aiConversation.appendUserPrompt(prompt)
        aiStatus = .starting
        updateAISpinner()
        needsDisplay = true

        reloadAIModeConfig()
        guard let cfg = configResult.config else {
            aiStatus = .failed("Config missing or invalid; run `tnt doctor` for details.")
            updateAISpinner()
            needsDisplay = true
            return
        }
        guard let agent = selectedAIAgent(config: cfg) else {
            aiStatus = .failed("No ACP agent configured.")
            updateAISpinner()
            needsDisplay = true
            return
        }

        let availability = registry.availability()
        guard let avail = availability.first(where: { $0.agent.id == agent.id }), avail.isAvailable, let resolved = avail.resolvedPath else {
            let diagnostic = availability.first(where: { $0.agent.id == agent.id })?.diagnostic
            aiStatus = .failed(diagnostic ?? "Agent command missing: \(agent.command)")
            updateAISpinner()
            needsDisplay = true
            return
        }

        let collector = ContextCollector(config: cfg)
        let activeSession = session
        Task { [weak self] in
            guard let self else { return }
            let snapshot = await collector.collect(session: activeSession)
            await MainActor.run {
                self.aiContextLine = self.contextLine(from: snapshot)
                self.startBackendIfNeeded(agent: agent, resolvedCommandPath: resolved, cwd: snapshot.cwd)
                self.consumeEvents(prompt: prompt, context: snapshot)
            }
        }
    }

    private func selectedAIAgent(config: TNTConfig) -> TNTConfig.Agent? {
        if let defaultID = config.ai.defaultAgentID {
            return config.agents.first { $0.id == defaultID }
        }
        return config.agents.first
    }

    private func startBackendIfNeeded(agent: TNTConfig.Agent, resolvedCommandPath: String, cwd: String?) {
        let key = "\(agent.id)|\(resolvedCommandPath)|\(cwd ?? "")"
        if backend != nil, activeAgentKey == key {
            return
        }
        streamTask?.cancel()
        backend?.end()
        backend = ACPAgentBackend(config: .init(agent: agent, resolvedCommandPath: resolvedCommandPath, cwd: cwd))
        activeAgentKey = key
    }

    private func consumeEvents(prompt: String, context: TerminalContextSnapshot) {
        guard let backend else { return }
        aiStatus = .thinking
        updateAISpinner()
        needsDisplay = true

        let policy = SafetyPolicy.fromConfig(configResult.config?.safety)
        let gate = PermissionGate(policy: policy) { [weak self] request, risk in
            await self?.presentApproval(request: request, risk: risk) ?? .deny
        }

        streamTask?.cancel()
        let stream = backend.submit(prompt: prompt, context: context)
        streamTask = Task { [weak self] in
            for await event in stream {
                await MainActor.run {
                    self?.handleAIEvent(event, gate: gate, backend: backend)
                }
            }
        }
    }

    private func handleAIEvent(_ event: AgentEvent, gate: PermissionGate, backend: ACPAgentBackend) {
        switch event {
        case .message(let text, _):
            guard shouldShowAIMessage(text) else { return }
            appendAIText(text)
            aiStatus = .typing
            updateAISpinner()
        case .plan(let text):
            appendAIText(text)
            aiStatus = .typing
            updateAISpinner()
        case .toolRequest(let title, _, _):
            aiStatus = .tool(title)
            updateAISpinner()
        case .permissionRequest(let id, _, _, let title, let optionIDs):
            aiStatus = .waitingForPermission
            updateAISpinner()
            needsDisplay = true
            Task { [weak self] in
                let chosen = await self?.presentPermissionOptions(title: title ?? "Permission required", optionIDs: optionIDs)
                backend.respondPermission(id: id, selectedOptionId: chosen)
                await MainActor.run {
                    self?.aiStatus = .thinking
                    self?.updateAISpinner()
                    self?.needsDisplay = true
                }
            }
        case .terminalCreateRequest(let id, _, let command, let args, let cwd):
            aiStatus = .waitingForPermission
            updateAISpinner()
            needsDisplay = true
            Task {
                let cmdLine = ([command] + args).joined(separator: " ")
                let decision = await gate.approve(.runCommand(command: cmdLine, cwd: cwd))
                if decision == .allow {
                    _ = await backend.approveTerminalCreate(id: id, command: command, args: args, cwd: cwd)
                } else {
                    backend.denyRequest(id: id)
                }
                await MainActor.run {
                    self.aiStatus = .thinking
                    self.updateAISpinner()
                    self.needsDisplay = true
                }
            }
        case .writeTextFileRequest(let id, _, let path, let content):
            aiStatus = .waitingForPermission
            updateAISpinner()
            needsDisplay = true
            Task {
                let decision = await gate.approve(.fileEdit(path: path, patch: content))
                if decision == .allow {
                    _ = await backend.approveWriteTextFile(id: id, path: path, content: content)
                } else {
                    backend.denyRequest(id: id)
                }
                await MainActor.run {
                    self.aiStatus = .thinking
                    self.updateAISpinner()
                    self.needsDisplay = true
                }
            }
        case .done:
            aiStatus = .done
            updateAISpinner()
        case .error(let message):
            aiStatus = .failed(message)
            updateAISpinner()
        }
        needsDisplay = true
    }

    private func updateAISpinner() {
        if aiStatus.isBusy {
            startAISpinner()
        } else {
            stopAISpinner()
        }
    }

    private func startAISpinner() {
        guard aiSpinnerTimer == nil else { return }
        aiSpinnerTimer = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.aiSpinnerIndex = (self.aiSpinnerIndex + 1) % self.aiSpinnerFrames.count
            self.needsDisplay = true
        }
    }

    private func stopAISpinner() {
        aiSpinnerTimer?.invalidate()
        aiSpinnerTimer = nil
        aiSpinnerIndex = 0
    }

    private func appendAIText(_ text: String) {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        aiConversation.appendAssistantText(normalized)
    }

    private func contextLine(from snapshot: TerminalContextSnapshot) -> String {
        var parts: [String] = []
        if let cwd = snapshot.cwd, !cwd.isEmpty {
            parts.append(abbreviatedHomePath(cwd))
        }
        if let branch = snapshot.gitBranch, !branch.isEmpty {
            parts.append(branch)
        }
        if !snapshot.recentOutputTail.isEmpty {
            parts.append("context ready")
        }
        return parts.joined(separator: " · ")
    }

    private func abbreviatedHomePath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        guard path == home || path.hasPrefix(home + "/") else { return path }
        return "~" + path.dropFirst(home.count)
    }

    private func shouldShowAIMessage(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("[status]") { return false }
        if trimmed.hasPrefix("[acp]") { return false }
        if trimmed.hasPrefix("[agent stderr]") { return false }
        if trimmed.hasPrefix("[done]") { return false }
        return true
    }

    func insertText(_ string: Any, replacementRange: NSRange) {
        let text = stringValue(from: string)
        guard !text.isEmpty else { return }
        if aiModeState == .active {
            aiMarkedText = ""
            aiDraft.append(text)
            needsDisplay = true
            return
        }
        writeToTerminal(text: text)
    }

    func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        guard aiModeState == .active else { return }
        aiMarkedText = stringValue(from: string)
        needsDisplay = true
    }

    func unmarkText() {
        guard aiModeState == .active else { return }
        if !aiMarkedText.isEmpty {
            aiDraft.append(aiMarkedText)
            aiMarkedText = ""
            needsDisplay = true
        }
    }

    func hasMarkedText() -> Bool {
        aiModeState == .active && !aiMarkedText.isEmpty
    }

    func markedRange() -> NSRange {
        guard hasMarkedText() else {
            return NSRange(location: NSNotFound, length: 0)
        }
        return NSRange(location: aiDraft.utf16.count, length: aiMarkedText.utf16.count)
    }

    func selectedRange() -> NSRange {
        NSRange(location: aiDraft.utf16.count + aiMarkedText.utf16.count, length: 0)
    }

    func validAttributesForMarkedText() -> [NSAttributedString.Key] {
        []
    }

    func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? {
        actualRange?.pointee = NSRange(location: 0, length: 0)
        return nil
    }

    func characterIndex(for point: NSPoint) -> Int {
        NSNotFound
    }

    func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        actualRange?.pointee = selectedRange()
        guard let window else { return .zero }
        let grid = aiGridSize()
        let row = aiModeState == .active ? max(0, grid.rows - 1) : max(0, min((latestSnapshot?.rows ?? 1) - 1, latestSnapshot?.cursorY ?? 0))
        let aiCol = 2 + AIInlineLayout.displayWidth(of: aiDraft + aiMarkedText)
        let shellCol = (latestSnapshot?.cursorX ?? 0) + 1
        let col = max(0, min(grid.cols - 1, aiModeState == .active ? aiCol : shellCol))
        let rect = NSRect(
            x: drawableBounds.minX + CGFloat(col) * CGFloat(metrics.cellWidthPx),
            y: drawableBounds.maxY - CGFloat(row + 1) * CGFloat(metrics.cellHeightPx),
            width: CGFloat(metrics.cellWidthPx),
            height: CGFloat(metrics.cellHeightPx)
        )
        return window.convertToScreen(convert(rect, to: nil))
    }

    private func stringValue(from value: Any) -> String {
        if let string = value as? String {
            return string
        }
        if let attributed = value as? NSAttributedString {
            return attributed.string
        }
        return ""
    }

    private func presentApproval(request: PermissionRequest, risk: RiskLevel) async -> PermissionDecision {
        await withCheckedContinuation { cont in
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.alertStyle = .warning
                alert.messageText = risk == .high ? "Approve high-risk request?" : "Approve request?"
                switch request {
                case .runCommand(let command, let cwd):
                    alert.informativeText = "Command: \(command)\nCWD: \(cwd ?? "(default)")"
                case .fileEdit(let path, _):
                    alert.informativeText = "Write file: \(path)"
                }
                alert.addButton(withTitle: "Allow")
                alert.addButton(withTitle: "Deny")
                let resp = alert.runModal()
                cont.resume(returning: resp == .alertFirstButtonReturn ? .allow : .deny)
            }
        }
    }

    private func presentPermissionOptions(title: String, optionIDs: [String]) async -> String? {
        await withCheckedContinuation { cont in
            DispatchQueue.main.async {
                let alert = NSAlert()
                alert.alertStyle = .informational
                alert.messageText = title
                if optionIDs.isEmpty {
                    alert.informativeText = "No options provided."
                    alert.addButton(withTitle: "OK")
                    _ = alert.runModal()
                    cont.resume(returning: nil)
                    return
                }
                for opt in optionIDs.prefix(3) {
                    alert.addButton(withTitle: opt)
                }
                alert.addButton(withTitle: "Cancel")
                let resp = alert.runModal()
                let idx = Int(resp.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue)
                if idx >= 0 && idx < min(3, optionIDs.count) {
                    cont.resume(returning: optionIDs[idx])
                } else {
                    cont.resume(returning: nil)
                }
            }
        }
    }

    private func controlData(for event: NSEvent) -> Data? {
        guard let scalar = event.charactersIgnoringModifiers?.unicodeScalars.first else { return nil }

        switch scalar.value {
        case 65...90:
            return Data([UInt8(scalar.value - 64)])
        case 97...122:
            return Data([UInt8(scalar.value - 96)])
        case 91:
            return Data([0x1b])
        case 92:
            return Data([0x1c])
        case 93:
            return Data([0x1d])
        case 94:
            return Data([0x1e])
        case 95:
            return Data([0x1f])
        case 63:
            return Data([0x7f])
        default:
            return nil
        }
    }

    private func pasteFromPasteboard() {
        guard let session else { return }
        let pasteboard = NSPasteboard.general
        if let str = pasteboard.string(forType: .string), !str.isEmpty {
            hidePassiveAIMode()
            session.write(text: str)
        }
    }

    private func writeToTerminal(text: String, hidePassive: Bool = true) {
        guard let session else { return }
        if hidePassive {
            hidePassiveAIMode()
        }
        session.write(text: text)
    }

    private func writeToTerminal(data: Data, hidePassive: Bool = true) {
        guard let session else { return }
        if hidePassive {
            hidePassiveAIMode()
        }
        session.write(data: data)
    }

    private func hidePassiveAIMode() {
        // AI Mode now uses an alternate screen, so there is no passive shell-surface
        // transcript to hide when normal PTY input resumes.
    }

    private func copyVisibleTextToPasteboard() {
        guard let snapshot = latestSnapshot else { return }
        let text = visibleText(from: snapshot)
        guard !text.isEmpty else { return }

        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }

    private func visibleText(from snapshot: TerminalFrameSnapshot) -> String {
        guard snapshot.cols > 0, snapshot.rows > 0 else { return "" }
        guard snapshot.cells.count >= snapshot.cols * snapshot.rows else { return "" }

        var lines: [String] = []
        lines.reserveCapacity(snapshot.rows)

        for row in 0..<snapshot.rows {
            let start = row * snapshot.cols
            let end = start + snapshot.cols
            var line = ""
            for cell in snapshot.cells[start..<end] {
                if cell.isWideTail {
                    continue
                }
                line.append(cell.isEmpty ? " " : cell.text)
            }
            lines.append(trimTrailingSpaces(line))
        }

        while lines.last?.isEmpty == true {
            lines.removeLast()
        }
        return lines.joined(separator: "\n")
    }

    private func trimTrailingSpaces(_ line: String) -> String {
        var end = line.endIndex
        while end > line.startIndex {
            let previous = line.index(before: end)
            guard line[previous] == " " || line[previous] == "\t" else { break }
            end = previous
        }
        return String(line[..<end])
    }

    private var drawableBounds: NSRect {
        bounds.insetBy(
            dx: contentInsets.left,
            dy: 0
        ).insetBy(
            dx: 0,
            dy: 0
        ).with(
            topInset: contentInsets.top,
            bottomInset: contentInsets.bottom
        )
    }

    private static func theme(for appearance: NSAppearance?) -> TerminalRenderTheme {
        AppAppearanceController.isDark(appearance) ? .dark : .light
    }
}

private extension NSRect {
    func with(topInset: CGFloat, bottomInset: CGFloat) -> NSRect {
        NSRect(
            x: origin.x,
            y: origin.y + bottomInset,
            width: width,
            height: max(0, height - topInset - bottomInset)
        )
    }
}
