import AppKit
import TNTACP
import TNTConfig
import TNTCore
import TNTSafety

private final class AIOverlayPromptField: NSTextField {
    var onDismiss: (() -> Void)?
    var onToggle: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        isBordered = false
        isBezeled = false
        drawsBackground = false
        textColor = NSColor.labelColor
        placeholderString = "ask the agent"
        font = .monospacedSystemFont(ofSize: 14, weight: .regular)
        focusRingType = .none
        cell?.usesSingleLineMode = true
        cell?.wraps = false
        cell?.isScrollable = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            onDismiss?()
            return
        }
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "k" {
            onToggle?()
            return
        }
        super.keyDown(with: event)
    }

    override func cancelOperation(_ sender: Any?) {
        onDismiss?()
    }
}

final class AIOverlay: NSView {
    var onDismiss: (() -> Void)?
    var onToggle: (() -> Void)?

    private weak var session: TerminalSession?

    private let agentPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let statusLabel = NSTextField(labelWithString: "")

    private let eventsTextView = NSTextView(frame: .zero)
    private let eventsScroll = NSScrollView(frame: .zero)

    private let promptField = AIOverlayPromptField(frame: .zero)
    private let sendButton = NSButton(title: "Send", target: nil, action: nil)
    private let cancelButton = NSButton(title: "Cancel", target: nil, action: nil)

    private var configResult = TNTConfigLoader.LoadResult(config: nil, diagnostics: TNTConfigDiagnostics())
    private var registry = AgentRegistry(agents: [])
    private var selectedAgentID: String?

    private var backend: ACPAgentBackend?
    private var streamTask: Task<Void, Never>?
    private var activeAgentKey: String?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        setupSubviews()
        reloadConfig()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    func focusPrompt() {
        window?.makeFirstResponder(promptField)
    }

    func activate(session: TerminalSession?) {
        self.session = session
        isHidden = false
        reloadConfig()
    }

    func deactivate() {
        streamTask?.cancel()
        streamTask = nil
        backend?.end()
        backend = nil
        activeAgentKey = nil
        session = nil
    }

    func reloadConfig() {
        configResult = TNTConfigLoader.load()
        if let cfg = configResult.config {
            registry = AgentRegistry(agents: cfg.agents)
            selectedAgentID = cfg.ai.defaultAgentID ?? cfg.agents.first?.id
        } else {
            registry = AgentRegistry(agents: [])
            selectedAgentID = nil
        }
        rebuildAgentPopup()
        updateStatus()
    }

    private func setupSubviews() {
        let panel = NSView(frame: .zero)
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.wantsLayer = true
        panel.layer?.backgroundColor = NSColor(calibratedWhite: 0.02, alpha: 0.0).cgColor

        let topRow = NSStackView()
        topRow.orientation = .horizontal
        topRow.alignment = .centerY
        topRow.spacing = 8
        topRow.translatesAutoresizingMaskIntoConstraints = false

        agentPopup.translatesAutoresizingMaskIntoConstraints = false
        agentPopup.target = self
        agentPopup.action = #selector(agentChanged(_:))

        statusLabel.font = .systemFont(ofSize: 11, weight: .regular)
        statusLabel.textColor = NSColor.tertiaryLabelColor
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        let agentLabel = NSTextField(labelWithString: "Agent")
        agentLabel.font = .systemFont(ofSize: 11, weight: .regular)
        agentLabel.textColor = NSColor.tertiaryLabelColor
        topRow.addArrangedSubview(agentLabel)
        topRow.addArrangedSubview(agentPopup)
        topRow.addArrangedSubview(NSView())
        topRow.addArrangedSubview(statusLabel)
        topRow.isHidden = true

        eventsTextView.isEditable = false
        eventsTextView.drawsBackground = false
        eventsTextView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        eventsTextView.textColor = NSColor.labelColor

        eventsScroll.documentView = eventsTextView
        eventsScroll.hasVerticalScroller = true
        eventsScroll.drawsBackground = false
        eventsScroll.translatesAutoresizingMaskIntoConstraints = false
        eventsScroll.isHidden = true

        promptField.translatesAutoresizingMaskIntoConstraints = false
        promptField.target = self
        promptField.action = #selector(submitPrompt(_:))
        promptField.onDismiss = { [weak self] in
            self?.onDismiss?()
        }
        promptField.onToggle = { [weak self] in
            self?.onToggle?()
        }

        sendButton.translatesAutoresizingMaskIntoConstraints = false
        sendButton.target = self
        sendButton.action = #selector(submitPrompt(_:))
        sendButton.bezelStyle = .rounded
        sendButton.controlSize = .regular
        sendButton.isHidden = true

        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.target = self
        cancelButton.action = #selector(cancelPrompt(_:))
        cancelButton.bezelStyle = .rounded
        cancelButton.controlSize = .regular
        cancelButton.isHidden = true

        let promptPrefix = NSTextField(labelWithString: "ai >")
        promptPrefix.font = .monospacedSystemFont(ofSize: 14, weight: .regular)
        promptPrefix.textColor = NSColor.secondaryLabelColor

        let bottomRow = NSStackView(views: [promptPrefix, promptField, sendButton, cancelButton])
        bottomRow.orientation = .horizontal
        bottomRow.alignment = .centerY
        bottomRow.spacing = 6
        bottomRow.translatesAutoresizingMaskIntoConstraints = false

        addSubview(panel)
        panel.addSubview(topRow)
        panel.addSubview(eventsScroll)
        panel.addSubview(bottomRow)

        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            panel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            panel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
            panel.heightAnchor.constraint(equalToConstant: 28),

            topRow.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            topRow.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),
            topRow.topAnchor.constraint(equalTo: panel.topAnchor, constant: 12),

            eventsScroll.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            eventsScroll.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),
            eventsScroll.topAnchor.constraint(equalTo: topRow.bottomAnchor, constant: 10),

            bottomRow.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 14),
            bottomRow.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -14),
            bottomRow.centerYAnchor.constraint(equalTo: panel.centerYAnchor),

            promptField.heightAnchor.constraint(equalToConstant: 22),
            sendButton.widthAnchor.constraint(equalToConstant: 64),
            cancelButton.widthAnchor.constraint(equalToConstant: 72),

            eventsScroll.heightAnchor.constraint(equalToConstant: 0)
        ])
    }

    private func rebuildAgentPopup() {
        agentPopup.removeAllItems()
        let agents = registry.agents
        for agent in agents {
            agentPopup.addItem(withTitle: agent.name)
            agentPopup.lastItem?.representedObject = agent.id
        }
        if let selectedAgentID, let idx = agents.firstIndex(where: { $0.id == selectedAgentID }) {
            agentPopup.selectItem(at: idx)
        } else {
            agentPopup.selectItem(at: 0)
            selectedAgentID = agents.first?.id
        }
    }

    private func updateStatus() {
        if configResult.diagnostics.hasErrors {
            statusLabel.stringValue = "Config issue"
            return
        }
        guard let cfg = configResult.config else {
            statusLabel.stringValue = ""
            return
        }
        let avail = AgentRegistry(agents: cfg.agents).availability()
        if let selected = selectedAgentID, let a = avail.first(where: { $0.agent.id == selected }) {
            statusLabel.stringValue = a.isAvailable ? "Ready" : (a.diagnostic ?? "Agent unavailable")
        } else {
            statusLabel.stringValue = "Select an agent"
        }
    }

    private func appendEvent(_ text: NSAttributedString) {
        let storage = eventsTextView.textStorage ?? NSTextStorage()
        if eventsTextView.textStorage == nil {
            eventsTextView.textStorage?.setAttributedString(storage)
        }
        storage.append(text)
        storage.append(NSAttributedString(string: "\n"))
        eventsTextView.scrollToEndOfDocument(nil)
    }

    private func appendPlain(_ text: String) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .regular),
            .foregroundColor: NSColor(calibratedWhite: 0.92, alpha: 1)
        ]
        appendEvent(NSAttributedString(string: text, attributes: attrs))
    }

    private func appendMarkdown(_ text: String) {
        if let att = try? AttributedString(markdown: text, options: .init(interpretedSyntax: .full), baseURL: nil) {
            appendEvent(NSAttributedString(att))
        } else {
            appendPlain(text)
        }
    }

    @objc private func agentChanged(_ sender: Any?) {
        if let id = agentPopup.selectedItem?.representedObject as? String {
            selectedAgentID = id
        }
        updateStatus()
    }

    @objc private func cancelPrompt(_ sender: Any?) {
        backend?.cancel()
        appendPlain("[cancel]")
    }

    @objc private func submitPrompt(_ sender: Any?) {
        let prompt = promptField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        promptField.stringValue = ""

        guard let cfg = configResult.config else {
            appendPlain("Config missing or invalid; run `tnt doctor` for details.")
            return
        }
        guard let agentID = selectedAgentID,
              let agent = cfg.agents.first(where: { $0.id == agentID }) else {
            appendPlain("No agent selected.")
            return
        }

        let availability = AgentRegistry(agents: cfg.agents).availability()
        guard let avail = availability.first(where: { $0.agent.id == agent.id }), avail.isAvailable, let resolved = avail.resolvedPath else {
            appendPlain("Agent command missing on PATH: \(agent.command)")
            return
        }

        let collector = ContextCollector(config: cfg)
        let session = self.session
        Task { [weak self] in
            guard let self else { return }
            let snapshot = await collector.collect(session: session)
            self.startBackendIfNeeded(agent: agent, resolvedCommandPath: resolved, cwd: snapshot.cwd)
            self.consumeEvents(prompt: prompt, context: snapshot)
        }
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

        let policy = SafetyPolicy.fromConfig(configResult.config?.safety)
        let gate = PermissionGate(policy: policy) { [weak self] request, risk in
            await self?.presentApproval(request: request, risk: risk) ?? .deny
        }

        appendPlain("› \(prompt)")

        streamTask?.cancel()
        let stream = backend.submit(prompt: prompt, context: context)
        streamTask = Task { [weak self] in
            for await event in stream {
                await MainActor.run {
                    self?.handleEvent(event, gate: gate, backend: backend)
                }
            }
        }
    }

    private func handleEvent(_ event: AgentEvent, gate: PermissionGate, backend: ACPAgentBackend) {
        switch event {
        case .message(let text, let format):
            if format == .markdown {
                appendMarkdown(text)
            } else {
                appendPlain(text)
            }
        case .plan(let text):
            appendPlain("Plan:\n\(text)")
        case .toolRequest(let title, let status, let kind):
            let s = [kind, status].compactMap { $0 }.joined(separator: " · ")
            appendPlain("[tool] \(title)\(s.isEmpty ? "" : " (\(s))")")
        case .permissionRequest(let id, _, _, let title, let optionIDs):
            Task { [weak self] in
                let chosen = await self?.presentPermissionOptions(title: title ?? "Permission required", optionIDs: optionIDs)
                backend.respondPermission(id: id, selectedOptionId: chosen)
            }
        case .terminalCreateRequest(let id, _, let command, let args, let cwd):
            Task {
                let cmdLine = ([command] + args).joined(separator: " ")
                let decision = await gate.approve(.runCommand(command: cmdLine, cwd: cwd))
                if decision == .allow {
                    _ = await backend.approveTerminalCreate(id: id, command: command, args: args, cwd: cwd)
                } else {
                    backend.denyRequest(id: id)
                }
            }
        case .writeTextFileRequest(let id, _, let path, let content):
            Task {
                let decision = await gate.approve(.fileEdit(path: path, patch: content))
                if decision == .allow {
                    _ = await backend.approveWriteTextFile(id: id, path: path, content: content)
                } else {
                    backend.denyRequest(id: id)
                }
            }
        case .done:
            appendPlain("[done]")
        case .error(let message):
            appendPlain("[error] \(message)")
        }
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
                // Prefer allow options first when present, but still ask explicitly.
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

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Esc
            onDismiss?()
            return
        }
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers?.lowercased() == "k" {
            onToggle?()
            return
        }
        super.keyDown(with: event)
    }
}
