import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindowControllers: [MainWindowController] = []
    private var settingsWindowController: SettingsWindowController?

    private var activeMainWindowController: MainWindowController? {
        if let controller = NSApplication.shared.keyWindow?.windowController as? MainWindowController {
            return controller
        }
        return mainWindowControllers.last
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppAppearanceController.applyFromConfig()
        openNewWindow(self)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        mainWindowControllers.forEach { $0.shutdown() }
    }

    @objc func openNewWindow(_ sender: Any?) {
        let controller = makeMainWindowController()
        controller.showWindow(sender)
    }

    @objc func openNewTab(_ sender: Any?) {
        guard let active = activeMainWindowController, let activeWindow = active.window else {
            openNewWindow(sender)
            return
        }

        let controller = makeMainWindowController()
        guard let tabWindow = controller.window else { return }
        activeWindow.addTabbedWindow(tabWindow, ordered: .above)
        controller.showWindow(sender)
        tabWindow.makeKeyAndOrderFront(sender)
    }

    @objc func closeFocusedTerminalSurface(_ sender: Any?) {
        activeMainWindowController?.closeFocusedPaneOrWindow()
    }

    @objc func splitFocusedPaneRight(_ sender: Any?) {
        activeMainWindowController?.splitFocusedPaneRight()
    }

    @objc func splitFocusedPaneDown(_ sender: Any?) {
        activeMainWindowController?.splitFocusedPaneDown()
    }

    @objc func toggleAIMode(_ sender: Any?) {
        activeMainWindowController?.toggleAIMode()
    }

    @objc func showSettings(_ sender: Any?) {
        let controller = settingsWindowController ?? SettingsWindowController()
        settingsWindowController = controller
        controller.showWindow(sender)
        controller.window?.makeKeyAndOrderFront(sender)
    }

    func reloadConfigDrivenUI() {
        Self.applyMenuKeybindings()
        mainWindowControllers.forEach { $0.reloadConfigDrivenUI() }
    }

    private func makeMainWindowController() -> MainWindowController {
        let controller = MainWindowController()
        controller.onClose = { [weak self, weak controller] _ in
            guard let self, let controller else { return }
            self.mainWindowControllers.removeAll { $0 === controller }
        }
        mainWindowControllers.append(controller)
        return controller
    }

    static func installMainMenu() {
        let mainMenu = NSMenu()
        NSApplication.shared.mainMenu = mainMenu

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)

        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu

        let settingsItem = NSMenuItem(
            title: "Settings...",
            action: #selector(AppDelegate.showSettings(_:)),
            keyEquivalent: ","
        )
        settingsItem.keyEquivalentModifierMask = [.command]
        settingsItem.target = NSApplication.shared.delegate
        appMenu.addItem(settingsItem)

        appMenu.addItem(.separator())

        let aiItem = NSMenuItem(
            title: "AI Mode",
            action: #selector(AppDelegate.toggleAIMode(_:)),
            keyEquivalent: KeyboardShortcut.configuredAIMode().keyEquivalent
        )
        aiItem.keyEquivalentModifierMask = KeyboardShortcut.configuredAIMode().modifierMask
        aiItem.target = NSApplication.shared.delegate
        appMenu.addItem(aiItem)

        appMenu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit TNT",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quitItem.keyEquivalentModifierMask = [.command]
        quitItem.target = NSApplication.shared
        appMenu.addItem(quitItem)

        let fileMenuItem = NSMenuItem()
        mainMenu.addItem(fileMenuItem)
        let fileMenu = NSMenu(title: "File")
        fileMenuItem.submenu = fileMenu

        let newWindowItem = NSMenuItem(
            title: "New Window",
            action: #selector(AppDelegate.openNewWindow(_:)),
            keyEquivalent: "n"
        )
        newWindowItem.keyEquivalentModifierMask = [.command]
        newWindowItem.target = NSApplication.shared.delegate
        fileMenu.addItem(newWindowItem)

        let newTabItem = NSMenuItem(
            title: "New Tab",
            action: #selector(AppDelegate.openNewTab(_:)),
            keyEquivalent: "t"
        )
        newTabItem.keyEquivalentModifierMask = [.command]
        newTabItem.target = NSApplication.shared.delegate
        fileMenu.addItem(newTabItem)

        fileMenu.addItem(.separator())

        let closeItem = NSMenuItem(
            title: "Close Pane",
            action: #selector(AppDelegate.closeFocusedTerminalSurface(_:)),
            keyEquivalent: "w"
        )
        closeItem.keyEquivalentModifierMask = [.command]
        closeItem.target = NSApplication.shared.delegate
        fileMenu.addItem(closeItem)

        let terminalMenuItem = NSMenuItem()
        mainMenu.addItem(terminalMenuItem)
        let terminalMenu = NSMenu(title: "Terminal")
        terminalMenuItem.submenu = terminalMenu

        let splitRightItem = NSMenuItem(
            title: "Split Right",
            action: #selector(AppDelegate.splitFocusedPaneRight(_:)),
            keyEquivalent: "d"
        )
        splitRightItem.keyEquivalentModifierMask = [.command]
        splitRightItem.target = NSApplication.shared.delegate
        terminalMenu.addItem(splitRightItem)

        let splitDownItem = NSMenuItem(
            title: "Split Down",
            action: #selector(AppDelegate.splitFocusedPaneDown(_:)),
            keyEquivalent: "d"
        )
        splitDownItem.keyEquivalentModifierMask = [.command, .shift]
        splitDownItem.target = NSApplication.shared.delegate
        terminalMenu.addItem(splitDownItem)

        applyMenuKeybindings()
    }

    static func applyMenuKeybindings() {
        let shortcut = KeyboardShortcut.configuredAIMode()
        guard let items = NSApplication.shared.mainMenu?.items else { return }
        for item in items {
            guard let submenu = item.submenu else { continue }
            for child in submenu.items where child.action == #selector(AppDelegate.toggleAIMode(_:)) {
                child.keyEquivalent = shortcut.keyEquivalent
                child.keyEquivalentModifierMask = shortcut.modifierMask
            }
        }
    }
}
