import AppKit
import Foundation

/// Keyboard and next-agent settings. Reads fall back to the default when the key was never written.
extension AppSettings {
    static let advanceToNextWaitingKey = "advanceToNextWaiting"
    static let showKeysOnRequestCardsKey = "showKeysOnRequestCards"
    static let doubleTapOpenEnabledKey = "doubleTapOpenEnabled"
    static let doubleTapModifierKey = "doubleTapModifier"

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
