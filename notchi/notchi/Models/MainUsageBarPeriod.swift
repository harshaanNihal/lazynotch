import Foundation

enum MainUsageBarPeriod: String, CaseIterable, Identifiable {
    case session
    case weekly

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .session: String(localized: "Session")
        case .weekly: String(localized: "Weekly")
        }
    }

    /// The window's length, as the usage page counts it: Devin's session quota is daily.
    func length(for provider: AgentProvider) -> TimeInterval {
        switch (self, provider) {
        case (.session, .devin): UsageMetrics.dayLength
        case (.session, _): UsageMetrics.sessionLength
        case (.weekly, _): UsageMetrics.weekLength
        }
    }

    func displayName(for provider: AgentProvider) -> String {
        switch (self, provider) {
        case (.session, .devin): String(localized: "Daily")
        default: displayName
        }
    }
}
