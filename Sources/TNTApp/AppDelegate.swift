import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindowController: MainWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = MainWindowController()
        controller.showWindow(self)
        mainWindowController = controller
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    @objc func toggleAIOverlay(_ sender: Any?) {
        mainWindowController?.toggleAIOverlay()
    }

    static func installMainMenu() {
        let mainMenu = NSMenu()
        NSApplication.shared.mainMenu = mainMenu

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)

        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu

        let aiItem = NSMenuItem(
            title: "AI Mode",
            action: #selector(AppDelegate.toggleAIOverlay(_:)),
            keyEquivalent: "k"
        )
        aiItem.keyEquivalentModifierMask = [.command]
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
    }
}
