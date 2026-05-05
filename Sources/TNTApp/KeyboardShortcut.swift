import AppKit
import TNTConfig

struct KeyboardShortcut: Equatable {
    var keyEquivalent: String
    var modifiers: NSEvent.ModifierFlags

    static let defaultAIMode = KeyboardShortcut(keyEquivalent: "i", modifiers: [.command])

    static func configuredAIMode() -> KeyboardShortcut {
        let raw = TNTConfigLoader.load().config?.keybindings.aiMode
        return parse(raw) ?? defaultAIMode
    }

    static func parse(_ raw: String?) -> KeyboardShortcut? {
        guard let raw else { return nil }
        let tokens = raw
            .lowercased()
            .replacingOccurrences(of: " ", with: "")
            .split(separator: "+")
            .map(String.init)
        guard let key = tokens.last, !key.isEmpty else { return nil }

        var modifiers: NSEvent.ModifierFlags = []
        for token in tokens.dropLast() {
            switch token {
            case "cmd", "command", "⌘":
                modifiers.insert(.command)
            case "shift", "⇧":
                modifiers.insert(.shift)
            case "opt", "option", "alt", "⌥":
                modifiers.insert(.option)
            case "ctrl", "control", "⌃":
                modifiers.insert(.control)
            default:
                return nil
            }
        }

        guard !modifiers.isEmpty else { return nil }
        return KeyboardShortcut(keyEquivalent: key, modifiers: modifiers)
    }

    func matches(_ event: NSEvent) -> Bool {
        let relevant = event.modifierFlags.intersection([.command, .shift, .option, .control])
        return relevant == modifiers && event.charactersIgnoringModifiers?.lowercased() == keyEquivalent
    }

    var modifierMask: NSEvent.ModifierFlags {
        modifiers
    }

    var displayName: String {
        var parts: [String] = []
        if modifiers.contains(.control) { parts.append("Ctrl") }
        if modifiers.contains(.option) { parts.append("Option") }
        if modifiers.contains(.shift) { parts.append("Shift") }
        if modifiers.contains(.command) { parts.append("Cmd") }
        parts.append(keyEquivalent.uppercased())
        return parts.joined(separator: "+")
    }
}
