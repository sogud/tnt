import AppKit
import TNTConfig

enum AppAppearanceController {
    static let didChangeNotification = Notification.Name("TNTAppAppearanceDidChange")

    static func applyFromConfig() {
        let config = TNTConfigLoader.load().config
        apply(config?.ui.appearance ?? .system)
    }

    static func apply(_ appearance: TNTConfig.UI.Appearance) {
        switch appearance {
        case .system:
            NSApp.appearance = nil
        case .light:
            NSApp.appearance = NSAppearance(named: .aqua)
        case .dark:
            NSApp.appearance = NSAppearance(named: .darkAqua)
        }
        NotificationCenter.default.post(name: didChangeNotification, object: appearance)
    }

    static func isDark(_ appearance: NSAppearance?) -> Bool {
        let match = appearance?.bestMatch(from: [.darkAqua, .aqua])
        return match == .darkAqua
    }
}
