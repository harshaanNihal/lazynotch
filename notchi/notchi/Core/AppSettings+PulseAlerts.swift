import Foundation

/// How long an agent may wait before the one reminder.
enum WaitReminderDelay: Int, CaseIterable, Hashable {
    case three = 3, five = 5, ten = 10

    var label: String { String(localized: "\(rawValue) min") }
}

/// How long a working agent may go silent before its word reads "quiet". Zero is off.
enum QuietWatchDelay: Int, CaseIterable, Hashable {
    case off = 0, five = 5, ten = 10, fifteen = 15

    var label: String { self == .off ? String(localized: "Off") : String(localized: "\(rawValue) min") }
}

extension AppSettings {
    static let quietWatchMinutesKey = "quietWatchMinutes"

    static let stayQuietInPaneKey = "stayQuietInPane"
    static let waitReminderEnabledKey = "waitReminderEnabled"
    static let waitReminderMinutesKey = "waitReminderMinutes"

    /// Default on: no glow when the agent's own pane is already in front.
    static func stayQuietInPane(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: stayQuietInPaneKey) as? Bool ?? true
    }

    /// Default off: one more nudge if an agent is still waiting.
    static func waitReminderEnabled(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: waitReminderEnabledKey) as? Bool ?? false
    }

    static func waitReminderDelay(in defaults: UserDefaults = .standard) -> WaitReminderDelay {
        WaitReminderDelay(rawValue: defaults.integer(forKey: waitReminderMinutesKey)) ?? .five
    }

    /// Default 5 minutes; an unset or unknown value reads as 5, and 0 is Off.
    static func quietWatchDelay(in defaults: UserDefaults = .standard) -> QuietWatchDelay {
        (defaults.object(forKey: quietWatchMinutesKey) as? Int).flatMap(QuietWatchDelay.init(rawValue:)) ?? .five
    }
}
