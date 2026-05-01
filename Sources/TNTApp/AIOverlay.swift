import AppKit
import TNTACP
import TNTConfig
import TNTCore
import TNTSafety

final class AIOverlay: NSView {
    var onDismiss: (() -> Void)?
    var onToggle: (() -> Void)?

    private weak var session: TerminalSession?

    private let agentPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let statusLabel = NSTextField(labelWithString: "")

    private let eventsTextView = NSTextView(frame: .zero)
    private let eventsScroll = NSScrollView(frame: .zero)

    private let promptField = NSTextField(frame: .zero)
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
        layer?.backgroundColor = NSColor(calibratedWhite: 0.02, alpha: 0.94).cgColor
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
        let topRow = NSStackView()
        topRow.orientation = .horizontal
        topRow.alignment = .centerY
        topRow.spacing = 8
        topRow.translatesAutoresizingMaskIntoConstraints = false

        agentPopup.translatesAutoresizingMaskIntoConstraints = false
        agentPopup.target = self
        agentPopup.action = #selector(agentChanged(_:))

        statusLabel.font = .systemFont(ofSize: 12, weight: .regular)
        statusLabel.textColor = NSColor(calibratedWhite: 0.85, alpha: 1)
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        topRow.addArrangedSubview(NSTextField(labelWithString: "Agent:"))
        topRow.addArrangedSubview(agentPopup)
        topRow.addArrangedSubview(NSView())
        topRow.addArrangedSubview(statusLabel)

        eventsTextView.isEditable = false
        eventsTextView.drawsBackground = false
        eventsTextView.font = .systemFont(ofSize: 12, weight: .regular)
        eventsTextView.textColor = NSColor(calibratedWhite: 0.9, alpha: 1)

        eventsScroll.documentView = eventsTextView
        eventsScroll.hasVerticalScroller = true
        eventsScroll.drawsBackground = false
        eventsScroll.translatesAutoresizingMaskIntoConstraints = false

        promptField.placeholderString = "Ask the agent…"
        promptField.translatesAutoresizingMaskIntoConstraints = false
        promptField.target = self
        promptField.action = #selector(submitPrompt(_:))

        sendButton.translatesAutoresizingMaskIntoConstraints = false
        sendButton.target = self
        sendButton.action = #selector(submitPrompt(_:))

        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.target = self
        cancelButton.action = #selector(cancelPrompt(_:))

        let bottomRow = NSStackView(views: [promptField, sendButton, cancelButton])
        bottomRow.orientation = .horizontal
        bottomRow.alignment = .centerY
        bottomRow.spacing = 8
        bottomRow.translatesAutoresizingMaskIntoConstraints = false

        addSubview(topRow)
        addSubview(eventsScroll)
        addSubview(bottomRow)

        NSLayoutConstraint.activate([
            topRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            topRow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            topRow.topAnchor.constraint(equalTo: topAnchor, constant: 10),

            eventsScroll.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            eventsScroll.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            eventsScroll.topAnchor.constraint(equalTo: topRow.bottomAnchor, constant: 10),

            bottomRow.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            bottomRow.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            bottomRow.topAnchor.constraint(equalTo: eventsScroll.bottomAnchor, constant: 10),
            bottomRow.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),

            promptField.heightAnchor.constraint(equalToConstant: 28),
            sendButton.widthAnchor.constraint(equalToConstant: 64),
            cancelButton.widthAnchor.constraint(equalToConstant: 72),

            eventsScroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 120)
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
            statusLabel.stringValue = configResult.diagnostics.items.map(\.message).joined(separator: " · ")
            return
        }
        guard let cfg = configResult.config else {
            statusLabel.stringValue = "No config loaded (create ~/.config/tnt/tnt.toml)"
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
        if let backend, activeAgentKey == key {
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
