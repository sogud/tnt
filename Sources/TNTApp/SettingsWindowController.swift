import AppKit
import TNTConfig

final class SettingsWindowController: NSWindowController {
    private enum Page: String, CaseIterable {
        case general = "General"
        case agents = "Agents"
        case safety = "Safety"
        case terminal = "Terminal"
        case raw = "Raw"

        var toolbarIdentifier: NSToolbarItem.Identifier {
            NSToolbarItem.Identifier("TNTSettings.\(rawValue)")
        }

        var symbolName: String {
            switch self {
            case .general: return "gearshape"
            case .agents: return "person.2"
            case .safety: return "lock.shield"
            case .terminal: return "terminal"
            case .raw: return "doc.plaintext"
            }
        }
    }

    private var settingsDocument = SettingsDocument()
    private var selectedPage: Page = .general

    private let content = NSView()
    private let titleLabel = NSTextField(labelWithString: "General")
    private let statusLabel = NSTextField(labelWithString: "Saved")
    private let messageLabel = NSTextField(labelWithString: "")

    private let appearancePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let aiEnabledSwitch = NSSwitch()
    private let defaultAgentPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let contextLinesField = NSTextField(string: "200")
    private let aiShortcutField = NSTextField(string: "cmd+i")

    private let agentPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let agentIDField = NSTextField(string: "")
    private let agentNameField = NSTextField(string: "")
    private let agentCommandField = NSTextField(string: "")
    private let agentArgsField = NSTextField(string: "")

    private let confirmRunSwitch = NSSwitch()
    private let confirmFileSwitch = NSSwitch()
    private let confirmHighRiskSwitch = NSSwitch()

    private let terminalTextView = NSTextView(frame: .zero)
    private let rawTextView = NSTextView(frame: .zero)
    private var registryInstallTask: Task<Void, Never>?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 760, height: 520),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Settings"
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.toolbarStyle = .preference
        window.backgroundColor = Self.windowBackground
        window.minSize = NSSize(width: 680, height: 440)

        super.init(window: window)
        setupToolbar()
        setupContent()
        reloadDocument()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func showWindow(_ sender: Any?) {
        reloadDocument()
        applyAppearanceColors()
        super.showWindow(sender)
    }

    private func setupContent() {
        guard let root = window?.contentView else { return }
        root.wantsLayer = false

        content.translatesAutoresizingMaskIntoConstraints = false
        content.wantsLayer = false

        let footer = footerView()
        footer.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = Self.primaryText
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        statusLabel.font = .systemFont(ofSize: 12, weight: .regular)
        statusLabel.textColor = Self.secondaryText
        statusLabel.alignment = .right
        statusLabel.translatesAutoresizingMaskIntoConstraints = false

        messageLabel.font = .systemFont(ofSize: 12, weight: .regular)
        messageLabel.textColor = Self.warningText
        messageLabel.lineBreakMode = .byTruncatingMiddle
        messageLabel.translatesAutoresizingMaskIntoConstraints = false

        root.addSubview(titleLabel)
        root.addSubview(statusLabel)
        root.addSubview(content)
        root.addSubview(messageLabel)
        root.addSubview(footer)

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 28),
            titleLabel.topAnchor.constraint(equalTo: root.topAnchor, constant: 28),

            statusLabel.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -28),
            statusLabel.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            statusLabel.leadingAnchor.constraint(greaterThanOrEqualTo: titleLabel.trailingAnchor, constant: 12),

            content.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 28),
            content.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -28),
            content.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 16),
            content.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -10),

            messageLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            messageLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            messageLabel.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -8),

            footer.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            footer.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            footer.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -16),
            footer.heightAnchor.constraint(equalToConstant: 32)
        ])
        applyAppearanceColors()
    }

    private func setupToolbar() {
        let toolbar = NSToolbar(identifier: NSToolbar.Identifier("TNTSettings.Toolbar"))
        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        toolbar.sizeMode = .regular
        toolbar.allowsUserCustomization = false
        toolbar.autosavesConfiguration = false
        toolbar.selectedItemIdentifier = selectedPage.toolbarIdentifier
        window?.toolbar = toolbar
    }

    private func applyAppearanceColors() {
        window?.backgroundColor = Self.windowBackground

        for textView in [terminalTextView, rawTextView] {
            textView.textColor = Self.primaryText
            textView.backgroundColor = Self.editorBackground
            textView.insertionPointColor = Self.primaryText
            textView.enclosingScrollView?.backgroundColor = Self.editorBackground
        }
    }

    private func footerView() -> NSView {
        let reload = NSButton(title: "Reload", target: self, action: #selector(reloadClicked(_:)))
        let create = NSButton(title: "Create Default Config", target: self, action: #selector(createDefaultClicked(_:)))
        let open = NSButton(title: "Open in Editor", target: self, action: #selector(openInEditorClicked(_:)))
        let save = NSButton(title: "Save", target: self, action: #selector(saveClicked(_:)))
        save.keyEquivalent = "\r"
        for button in [reload, create, open, save] {
            button.bezelStyle = .rounded
            button.controlSize = .regular
        }
        let spacer = NSView()
        let stack = NSStackView(views: [reload, create, spacer, open, save])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 8
        return stack
    }

    private func renderPage() {
        content.subviews.forEach { $0.removeFromSuperview() }
        titleLabel.stringValue = selectedPage.rawValue
        switch selectedPage {
        case .general:
            renderGeneral()
        case .agents:
            renderAgents()
        case .safety:
            renderSafety()
        case .terminal:
            renderTerminal()
        case .raw:
            renderRaw()
        }
        updateStatus()
        window?.toolbar?.selectedItemIdentifier = selectedPage.toolbarIdentifier
    }

    private func renderGeneral() {
        let config = currentConfigOrDefault()
        appearancePopup.removeAllItems()
        for appearance in TNTConfig.UI.Appearance.allCases {
            appearancePopup.addItem(withTitle: appearance.rawValue.capitalized)
            appearancePopup.lastItem?.representedObject = appearance.rawValue
        }
        appearancePopup.selectItem(withTitle: config.ui.appearance.rawValue.capitalized)
        appearancePopup.target = self
        appearancePopup.action = #selector(formChanged(_:))

        aiEnabledSwitch.state = config.ai.enabled ? .on : .off
        aiEnabledSwitch.target = self
        aiEnabledSwitch.action = #selector(formChanged(_:))

        defaultAgentPopup.removeAllItems()
        defaultAgentPopup.addItem(withTitle: "First configured agent")
        defaultAgentPopup.lastItem?.representedObject = ""
        for agent in config.agents {
            defaultAgentPopup.addItem(withTitle: agent.name)
            defaultAgentPopup.lastItem?.representedObject = agent.id
        }
        if let defaultAgentID = config.ai.defaultAgentID, let index = config.agents.firstIndex(where: { $0.id == defaultAgentID }) {
            defaultAgentPopup.selectItem(at: index + 1)
        } else {
            defaultAgentPopup.selectItem(at: 0)
        }
        defaultAgentPopup.target = self
        defaultAgentPopup.action = #selector(formChanged(_:))

        contextLinesField.stringValue = "\(config.ai.contextLines)"
        contextLinesField.target = self
        contextLinesField.action = #selector(formChanged(_:))

        aiShortcutField.stringValue = config.keybindings.aiMode
        aiShortcutField.placeholderString = "cmd+i"
        aiShortcutField.target = self
        aiShortcutField.action = #selector(formChanged(_:))

        setContentStack([
            row("Appearance", appearancePopup),
            row("AI enabled", aiEnabledSwitch),
            row("Default agent", defaultAgentPopup),
            row("Context lines", contextLinesField),
            row("AI shortcut", aiShortcutField),
            note("General settings are written to ~/.config/tnt/tnt.toml.")
        ])
    }

    private func renderAgents() {
        let config = currentConfigOrDefault()
        rebuildAgentPopup(config: config)
        fillAgentFields(config: config)

        for field in [agentIDField, agentNameField, agentCommandField, agentArgsField] {
            field.target = self
            field.action = #selector(agentFormChanged(_:))
        }

        let installCodex = NSButton(title: "Install/Update Codex", target: self, action: #selector(installCodexClicked(_:)))
        let add = NSButton(title: "Add Agent", target: self, action: #selector(addAgentClicked(_:)))
        let remove = NSButton(title: "Remove", target: self, action: #selector(removeAgentClicked(_:)))
        installCodex.bezelStyle = .rounded
        add.bezelStyle = .rounded
        remove.bezelStyle = .rounded
        let buttons = NSStackView(views: [installCodex, add, remove])
        buttons.orientation = .horizontal
        buttons.spacing = 8

        setContentStack([
            row("Selected", agentPopup),
            row("ID", agentIDField),
            row("Name", agentNameField),
            row("Command", agentCommandField),
            row("Args", agentArgsField),
            row("", buttons),
            note("Codex is installed as an external ACP stdio adapter from the ACP registry. Manual command entries are preserved unless you explicitly install or update."),
            note("Args are space-separated for the form view. Use Raw for quoted or complex args.")
        ])
    }

    private func renderSafety() {
        let config = currentConfigOrDefault()
        confirmRunSwitch.state = config.safety.confirmRunCommand ? .on : .off
        confirmFileSwitch.state = config.safety.confirmFileEdit ? .on : .off
        confirmHighRiskSwitch.state = config.safety.confirmHighRisk ? .on : .off
        for control in [confirmRunSwitch, confirmFileSwitch, confirmHighRiskSwitch] {
            control.target = self
            control.action = #selector(formChanged(_:))
        }
        setContentStack([
            row("Run commands", confirmRunSwitch),
            row("File edits", confirmFileSwitch),
            row("High risk", confirmHighRiskSwitch),
            note("When enabled, PermissionGate asks before allowing the action.")
        ])
    }

    private func renderTerminal() {
        terminalTextView.string = settingsDocument.ghosttyText
        configureEditor(terminalTextView)
        setContentView(scrollView(for: terminalTextView))
    }

    private func renderRaw() {
        rawTextView.string = settingsDocument.tntText
        configureEditor(rawTextView)
        setContentView(scrollView(for: rawTextView))
    }

    private func setContentStack(_ views: [NSView]) {
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        setContentView(stack)
    }

    private func setContentView(_ view: NSView) {
        content.addSubview(view)
        view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            view.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            view.topAnchor.constraint(equalTo: content.topAnchor, constant: 18),
            view.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -18)
        ])
    }

    private func row(_ label: String, _ control: NSView) -> NSView {
        let labelView = NSTextField(labelWithString: label)
        labelView.font = .systemFont(ofSize: 13, weight: .regular)
        labelView.textColor = Self.secondaryText
        labelView.alignment = .right
        labelView.widthAnchor.constraint(equalToConstant: 120).isActive = true
        control.widthAnchor.constraint(greaterThanOrEqualToConstant: 260).isActive = true
        let stack = NSStackView(views: [labelView, control])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 14
        return stack
    }

    private func note(_ text: String) -> NSView {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 12, weight: .regular)
        label.textColor = Self.tertiaryText
        label.maximumNumberOfLines = 2
        label.lineBreakMode = .byWordWrapping
        label.preferredMaxLayoutWidth = 460
        return label
    }

    private func configureEditor(_ textView: NSTextView) {
        textView.isEditable = true
        textView.isRichText = false
        textView.allowsUndo = true
        textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.textColor = Self.primaryText
        textView.backgroundColor = Self.editorBackground
        textView.insertionPointColor = Self.primaryText
        textView.delegate = self
    }

    private func scrollView(for textView: NSTextView) -> NSScrollView {
        let scroll = NSScrollView(frame: .zero)
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.drawsBackground = true
        scroll.backgroundColor = Self.editorBackground
        scroll.borderType = .noBorder
        scroll.documentView = textView
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = true
        textView.autoresizingMask = [.width]
        return scroll
    }

    private func reloadDocument() {
        settingsDocument.reload()
        renderPage()
    }

    private func updateStatus() {
        statusLabel.stringValue = settingsDocument.statusText
        statusLabel.textColor = settingsDocument.isDirty ? Self.warningText : Self.secondaryText
        messageLabel.stringValue = settingsDocument.diagnostics.joined(separator: " · ")
    }

    private func currentConfigOrDefault() -> TNTConfig {
        switch settingsDocument.parsedConfig() {
        case .success(let config): return config
        case .failure: return TNTConfig()
        }
    }

    private func applyFormToDocument() {
        var config = currentConfigOrDefault()
        let rawAppearance = appearancePopup.selectedItem?.representedObject as? String
        config.ui.appearance = rawAppearance.flatMap(TNTConfig.UI.Appearance.init(rawValue:)) ?? .system
        config.ai.enabled = aiEnabledSwitch.state == .on
        config.ai.defaultAgentID = (defaultAgentPopup.selectedItem?.representedObject as? String).flatMap { $0.isEmpty ? nil : $0 }
        config.ai.contextLines = max(1, Int(contextLinesField.stringValue) ?? TNTConfigLoader.defaultContextLines)
        config.keybindings.aiMode = aiShortcutField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "cmd+i" : aiShortcutField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        config.safety.confirmRunCommand = confirmRunSwitch.state == .on
        config.safety.confirmFileEdit = confirmFileSwitch.state == .on
        config.safety.confirmHighRisk = confirmHighRiskSwitch.state == .on
        settingsDocument.applyConfig(config)
        AppAppearanceController.apply(config.ui.appearance)
        applyAppearanceColors()
        updateStatus()
    }

    private func rebuildAgentPopup(config: TNTConfig) {
        agentPopup.removeAllItems()
        for agent in config.agents {
            agentPopup.addItem(withTitle: agent.name)
            agentPopup.lastItem?.representedObject = agent.id
        }
        if config.agents.isEmpty {
            agentPopup.addItem(withTitle: "No agents")
        }
        agentPopup.target = self
        agentPopup.action = #selector(agentChanged(_:))
    }

    private func fillAgentFields(config: TNTConfig) {
        guard let selectedID = agentPopup.selectedItem?.representedObject as? String,
              let agent = config.agents.first(where: { $0.id == selectedID }) ?? config.agents.first else {
            agentIDField.stringValue = ""
            agentNameField.stringValue = ""
            agentCommandField.stringValue = ""
            agentArgsField.stringValue = ""
            return
        }
        agentIDField.stringValue = agent.id
        agentNameField.stringValue = agent.name
        agentCommandField.stringValue = agent.command
        agentArgsField.stringValue = agent.args.joined(separator: " ")
    }

    private func updateSelectedAgent() {
        var config = currentConfigOrDefault()
        let selectedID = agentPopup.selectedItem?.representedObject as? String
        guard let index = config.agents.firstIndex(where: { $0.id == selectedID }) else { return }
        config.agents[index].id = agentIDField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        config.agents[index].name = agentNameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        config.agents[index].command = agentCommandField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        config.agents[index].args = agentArgsField.stringValue.split(separator: " ").map(String.init)
        if config.ai.defaultAgentID == selectedID {
            config.ai.defaultAgentID = config.agents[index].id
        }
        settingsDocument.applyConfig(config)
        renderAgents()
    }

    @objc private func formChanged(_ sender: Any?) {
        applyFormToDocument()
    }

    @objc private func agentChanged(_ sender: Any?) {
        fillAgentFields(config: currentConfigOrDefault())
    }

    @objc private func agentFormChanged(_ sender: Any?) {
        updateSelectedAgent()
    }

    @objc private func addAgentClicked(_ sender: Any?) {
        var config = currentConfigOrDefault()
        let base = "agent"
        var id = base
        var n = 1
        while config.agents.contains(where: { $0.id == id }) {
            n += 1
            id = "\(base)\(n)"
        }
        config.agents.append(TNTConfig.Agent(id: id, name: "Codex", command: "codex-acp"))
        settingsDocument.applyConfig(config)
        renderAgents()
    }

    @objc private func removeAgentClicked(_ sender: Any?) {
        var config = currentConfigOrDefault()
        guard let selectedID = agentPopup.selectedItem?.representedObject as? String else { return }
        config.agents.removeAll { $0.id == selectedID }
        if config.ai.defaultAgentID == selectedID {
            config.ai.defaultAgentID = config.agents.first?.id
        }
        settingsDocument.applyConfig(config)
        renderAgents()
    }

    @objc private func installCodexClicked(_ sender: Any?) {
        messageLabel.stringValue = "Installing Codex ACP adapter from ACP registry..."
        statusLabel.stringValue = "Installing"
        statusLabel.textColor = Self.warningText

        registryInstallTask?.cancel()
        registryInstallTask = Task { [weak self] in
            let client = ACPRegistryClient()
            let installer = ACPAgentInstaller()
            do {
                let agent = try await client.fetchAgent(id: "codex-acp")
                let result = try await installer.install(agent: agent)
                await MainActor.run {
                    self?.finishCodexInstall(result)
                }
            } catch {
                await MainActor.run {
                    self?.messageLabel.stringValue = String(describing: error)
                    self?.statusLabel.stringValue = "Install failed"
                    self?.statusLabel.textColor = Self.warningText
                }
            }
        }
    }

    private func finishCodexInstall(_ result: ACPAgentInstallResult) {
        switch settingsDocument.upsertAgent(result.tntAgent) {
        case .success:
            switch settingsDocument.save() {
            case .success:
                (NSApp.delegate as? AppDelegate)?.reloadConfigDrivenUI()
                renderPage()
                messageLabel.stringValue = "Installed Codex ACP adapter: \(result.commandPath)"
            case .failure(let error):
                messageLabel.stringValue = error.description
                statusLabel.stringValue = "Save failed"
                statusLabel.textColor = Self.warningText
            }
        case .failure(let error):
            messageLabel.stringValue = error.description
            statusLabel.stringValue = "Invalid TOML"
            statusLabel.textColor = Self.warningText
        }
    }

    @objc private func reloadClicked(_ sender: Any?) {
        reloadDocument()
    }

    @objc private func createDefaultClicked(_ sender: Any?) {
        settingsDocument.createDefaultConfig()
        renderPage()
    }

    @objc private func openInEditorClicked(_ sender: Any?) {
        let path = selectedPage == .terminal ? settingsDocument.paths.ghosttyPath : settingsDocument.paths.tntPath
        NSWorkspace.shared.open(URL(fileURLWithPath: path))
    }

    @objc private func saveClicked(_ sender: Any?) {
        if selectedPage == .terminal {
            settingsDocument.ghosttyText = terminalTextView.string
        }
        if selectedPage == .raw {
            settingsDocument.tntText = rawTextView.string
        }
        switch settingsDocument.save() {
        case .success:
            if case .success(let config) = settingsDocument.parsedConfig() {
                AppAppearanceController.apply(config.ui.appearance)
            }
            (NSApp.delegate as? AppDelegate)?.reloadConfigDrivenUI()
            renderPage()
        case .failure(let error):
            messageLabel.stringValue = error.description
            statusLabel.stringValue = "Invalid TOML"
            statusLabel.textColor = Self.warningText
        }
    }

    private static let windowBackground = NSColor.windowBackgroundColor
    private static let editorBackground = NSColor.textBackgroundColor
    private static let primaryText = NSColor.labelColor
    private static let secondaryText = NSColor.secondaryLabelColor
    private static let tertiaryText = NSColor.tertiaryLabelColor
    private static let warningText = NSColor.systemOrange
}

extension SettingsWindowController: NSToolbarDelegate {
    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace] + Page.allCases.map(\.toolbarIdentifier) + [.flexibleSpace]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        Page.allCases.map(\.toolbarIdentifier) + [.flexibleSpace]
    }

    func toolbarSelectableItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        Page.allCases.map(\.toolbarIdentifier)
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        guard let page = Page.allCases.first(where: { $0.toolbarIdentifier == itemIdentifier }) else {
            return nil
        }

        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        item.label = page.rawValue
        item.paletteLabel = page.rawValue
        item.toolTip = page.rawValue
        item.image = NSImage(systemSymbolName: page.symbolName, accessibilityDescription: page.rawValue)
        item.target = self
        item.action = #selector(selectToolbarPage(_:))
        return item
    }

    @objc private func selectToolbarPage(_ sender: NSToolbarItem) {
        guard let page = Page.allCases.first(where: { $0.toolbarIdentifier == sender.itemIdentifier }) else {
            return
        }
        selectedPage = page
        renderPage()
    }
}

extension SettingsWindowController: NSTextViewDelegate {
    func textDidChange(_ notification: Notification) {
        if notification.object as AnyObject? === terminalTextView {
            settingsDocument.ghosttyText = terminalTextView.string
        } else if notification.object as AnyObject? === rawTextView {
            settingsDocument.tntText = rawTextView.string
        }
        updateStatus()
    }
}
