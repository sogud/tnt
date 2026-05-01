import AppKit

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)

AppDelegate.installMainMenu()

app.activate(ignoringOtherApps: true)
app.run()

