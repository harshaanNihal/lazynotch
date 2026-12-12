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
