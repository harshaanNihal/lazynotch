import Foundation

/// How long an agent may wait before the one reminder.
enum WaitReminderDelay: Int, CaseIterable, Hashable {
    case three = 3, five = 5, ten = 10

    var label: String { String(localized: "\(rawValue) min") }
}

extension AppSettings {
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
}
