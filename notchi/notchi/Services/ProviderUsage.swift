import Foundation

/// What the ring, the usage bar and the limits strip read from a provider's usage, without knowing which provider it is.
@MainActor
protocol ProviderUsage: AnyObject {
    /// Whether this provider's usage is switched on (Claude and Codex are opt-in; Devin is always on).
    var isEnabled: Bool { get }
    /// Every quota window it holds, for comparing headroom across providers.
    var windows: [UsageWindow] { get }
    /// The ring's own-provider fallback: the session window, else the weekly one.
    var headline: QuotaPeriod? { get }
    /// No cap to count against: Codex credits without quota, Devin without quota.
    var isUnlimited: Bool { get }
    /// When the figures last came from the provider; nil before the first read.
    var lastUpdated: Date? { get }
}

extension ProviderUsage {
    var headline: QuotaPeriod? { nil }
    var isUnlimited: Bool { false }
    var lastUpdated: Date? { nil }
}

enum ProviderUsages {
    /// Each provider's shared usage, as `integration.usage` hands it out.
    static var live: [AgentProvider: any ProviderUsage] {
        Dictionary(uniqueKeysWithValues: AgentProvider.allCases.compactMap { provider in
            provider.integration.usage.map { (provider, $0) }
        })
    }

    /// The same lookup with the services a view or test holds. Antigravity has no ring or bar of its own.
    static func make(claude: any ProviderUsage, codex: any ProviderUsage, devin: any ProviderUsage) -> [AgentProvider: any ProviderUsage] {
        [.claude: claude, .codex: codex, .devin: devin]
    }
}
