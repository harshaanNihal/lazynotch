import SwiftUI

extension NotchContentView {
    static func collapsedRingProvider(
        spriteSession: SessionData?,
        effectiveSession: SessionData?,
        lastUsedProvider: AgentProvider
    ) -> AgentProvider {
        (spriteSession ?? effectiveSession)?.provider ?? lastUsedProvider
    }

    enum CollapsedRingContent: Equatable {
        case percentage(Int)
        case unlimited
    }

    /// What the ring shows for its provider: the headline window, else "unlimited" when the provider has no cap.
    static func collapsedRingContent(isUsageEnabled: Bool, usage: (any ProviderUsage)?) -> CollapsedRingContent? {
        guard isUsageEnabled, let usage else { return nil }
        if let headline = usage.headline { return .percentage(headline.usagePercentage) }
        return usage.isUnlimited ? .unlimited : nil
    }
}

/// The text beside the closed-notch ring: the percent, or the minutes left once the projected pace runs out before the window resets.
enum CollapsedRingLabel {
    /// The projected minutes left, when they land before the window resets; nil otherwise, including after the reset.
    static func runOutMinutes(minutesLeftProjected: Int?, minutesToReset: Int?) -> Int? {
        guard let minutesLeftProjected, let minutesToReset, minutesToReset > 0, minutesLeftProjected < minutesToReset else { return nil }
        return minutesLeftProjected
    }

    static func text(percent: Int, minutesLeftProjected: Int?, minutesToReset: Int?) -> String {
        guard let minutes = runOutMinutes(minutesLeftProjected: minutesLeftProjected, minutesToReset: minutesToReset) else {
            return EarLayout.percentText(percent)
        }
        return minutesText(minutes)
    }

    /// "25m" under an hour, then "1h": the hour alone keeps the label no wider than "100%".
    static func minutesText(_ minutes: Int) -> String {
        let total = max(0, minutes)
        return total < 60 ? "\(total)m" : "\(total / 60)h"
    }
}
