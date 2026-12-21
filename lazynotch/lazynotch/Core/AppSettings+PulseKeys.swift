import AppKit
import Foundation

/// Keyboard and next-agent settings. Reads fall back to the default when the key was never written.
extension AppSettings {
    static let advanceToNextWaitingKey = "advanceToNextWaiting"
    static let showKeysOnRequestCardsKey = "showKeysOnRequestCards"
    static let doubleTapOpenEnabledKey = "doubleTapOpenEnabled"
    static let doubleTapModifierKey = "doubleTapModifier"
    static let keyboardFocusKey = "keyboardFocusWhenOpened"

    static func keyboardFocus(in defaults: UserDefaults = .standard) -> KeyboardFocusMode {
        #if DEBUG
        if ProcessInfo.processInfo.environment["NOTCHDECK_NO_FOCUS"] == "1" { return .never }
        #endif
        return KeyboardFocusMode(rawValue: defaults.string(forKey: keyboardFocusKey) ?? "") ?? .whenIOpenIt
    }

    static func advanceToNextWaiting(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: advanceToNextWaitingKey) as? Bool ?? true
    }

    static func showKeysOnRequestCards(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: showKeysOnRequestCardsKey) as? Bool ?? true
    }

    static func doubleTapOpenEnabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: doubleTapOpenEnabledKey) as? Bool ?? false
    }

    static func doubleTapModifier(in defaults: UserDefaults = .standard) -> DoubleTapModifier {
        DoubleTapModifier(rawValue: defaults.string(forKey: doubleTapModifierKey) ?? "") ?? .control
    }
}

enum DoubleTapModifier: String, CaseIterable {
    case control, option

    var flag: NSEvent.ModifierFlags { self == .control ? .control : .option }
    var symbol: String { self == .control ? "⌃" : "⌥" }
}

/// "Keyboard focus when the panel opens" (Settings > General > Panel).
enum KeyboardFocusMode: String, CaseIterable {
    case whenIOpenIt, never, always

    var label: String {
        switch self {
        case .whenIOpenIt: String(localized: "When I open it")
        case .never: String(localized: "Never")
        case .always: String(localized: "Always")
        }
    }
}

/// Why the panel is open, so keystrokes only move when the user asked for it.
enum PanelOpenReason {
    /// Click on the notch or a sprite, the global shortcut, a double-tap: a deliberate open.
    case user
    /// The pointer rested on the notch.
    case hover
    /// Nobody asked: first-run setup, debug launch routes, anything the app opens itself.
    case automatic
}

/// Whether the panel may become the key window. Automatic opens never do, in any mode.
/// Hover opens take focus only in "Always"; "Never" refuses everything.
func shouldTakeKeyboardFocus(reason: PanelOpenReason, setting: KeyboardFocusMode) -> Bool {
    switch (reason, setting) {
    case (.automatic, _), (_, .never): false
    case (.user, _): true
    case (.hover, let setting): setting == .always
    }
}
