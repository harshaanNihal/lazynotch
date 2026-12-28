import SwiftUI

/// One quota window of one provider, as the closed-notch ring and the Usage limits strip compare them.
struct UsageWindow: Equatable {
    let source: AgentProvider
    let title: String
    let isWeekly: Bool
    let period: QuotaPeriod
    let isStale: Bool

    var percentage: Int { period.usagePercentage }

    /// "Claude weekly", "Codex session".
    var name: String {
        String(localized: "\(source.displayName) \(title.lowercased(with: .autoupdatingCurrent))", comment: "A quota window's name: provider, then the period in lower case, for example Claude weekly.")
    }

    /// "Claude weekly · 95% · resets Fri 11:09 · in 2d", plus "· runs out in ~25m" when the ring shows that run-out.
    func tooltip(now: Date = Date(), runsOutInMinutes: Int? = nil) -> String {
        let runsOut = runsOutInMinutes.map { String(localized: "runs out in ~\(CollapsedRingLabel.minutesText($0))") }
        return [name, "\(percentage)%", Self.resetClause(period, now: now), runsOut].compactMap { $0 }.joined(separator: " · ")
    }

    /// "resets 11:09 · in 2h" within a day, "resets Fri 11:09 · in 2d 4h" beyond it.
    static func resetClause(_ period: QuotaPeriod, now: Date = Date()) -> String? {
        guard let date = period.resetDate, date > now, let relative = period.formattedResetTime else { return nil }
        let clock = date.timeIntervalSince(now) < 24 * 3600
            ? date.formatted(.dateTime.hour().minute())
            : date.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        return String(localized: "resets \(clock) · in \(relative)")
    }

    /// The fullest window that isn't stale. A tie goes to `preferring`'s provider.
    static func tightest(_ windows: [UsageWindow], preferring: AgentProvider) -> UsageWindow? {
        let fresh = windows.filter { !$0.isStale }
        guard let top = fresh.map(\.percentage).max() else { return nil }
        let tied = fresh.filter { $0.percentage == top }
        return tied.first { $0.source == preferring } ?? tied.first
    }

    /// Every window the providers hold. A disabled or empty provider contributes nothing.
    @MainActor
    static func all(_ usages: [any ProviderUsage]) -> [UsageWindow] {
        usages.flatMap(\.windows)
    }

    /// Every window the running app holds, each enabled Claude account's included.
    @MainActor
    static func live() -> [UsageWindow] { live(defaultClaude: .shared, codex: .shared, devin: .shared) }

    /// The same for the services a view holds: every Claude account passed, then Codex, Devin and Antigravity.
    @MainActor
    static func all(
        claude: [ClaudeUsageService],
        codex: CodexUsageService?,
        devin: DevinUsageService?,
        antigravity: AntigravityUsageStore?
    ) -> [UsageWindow] {
        var usages: [any ProviderUsage] = claude
        if let codex { usages.append(codex) }
        if let devin { usages.append(devin) }
        if let antigravity { usages.append(antigravity) }
        return all(usages)
    }

    /// The windows a provider reports, skipping the periods it doesn't have.
    static func windows(
        _ source: AgentProvider, _ entries: [(title: String, weekly: Bool, period: QuotaPeriod?, stale: Bool)]
    ) -> [UsageWindow] {
        entries.compactMap { entry in
            entry.period.map { UsageWindow(source: source, title: entry.title, isWeekly: entry.weekly, period: $0, isStale: entry.stale) }
        }
    }

    /// The fullest fresh window across every provider and enabled Claude account, or across `only`'s own when the
    /// ring is set to one provider. `defaultClaude` stands in for the default account.
    @MainActor
    static func tightest(
        defaultClaude: ClaudeUsageService,
        codex: CodexUsageService?,
        devin: DevinUsageService?,
        preferring: AgentProvider,
        only: AgentProvider?
    ) -> UsageWindow? {
        let windows = live(defaultClaude: defaultClaude, codex: codex, devin: devin).filter { only == nil || $0.source == only }
        return tightest(windows, preferring: preferring)
    }

    @MainActor
    private static func live(defaultClaude: ClaudeUsageService, codex: CodexUsageService?, devin: DevinUsageService?) -> [UsageWindow] {
        // Each provider counts only while it is on, so the ring needs no single master switch.
        var usages: [any ProviderUsage] = ClaudeUsageServices.shared.enabledServices(replacingDefaultWith: defaultClaude)
        if let codex { usages.append(codex) }
        if let devin { usages.append(devin) }
        usages.append(AntigravityUsageStore.shared)
        return all(usages.filter(\.isEnabled))
    }
}

/// What the closed-notch ring shows. One rule for the view and for `NotchPanelManager`'s idle-compaction check,
/// so the notch never compacts away a ring the view would draw.
enum CollapsedRing {
    /// The fullest fresh window across every provider, account and Antigravity; failing that, the ring provider's
    /// own usage, including "unlimited". `session` is the one the ring follows, `nil` when idle. With `only` set,
    /// both readings come from that provider and no other.
    @MainActor
    static func content(
        for session: SessionData?,
        claude: ClaudeUsageService = .shared,
        codex: CodexUsageService = .shared,
        devin: DevinUsageService = .shared,
        only: AgentProvider?
    ) -> NotchContentView.CollapsedRingContent? {
        let provider = only ?? NotchContentView.collapsedRingProvider(
            spriteSession: session, effectiveSession: nil, lastUsedProvider: AppSettings.lastUsedAgentProvider
        )
        if let window = UsageWindow.tightest(defaultClaude: claude, codex: codex, devin: devin, preferring: provider, only: only) {
            let accounts = ClaudeUsageServices.shared.enabledServices(replacingDefaultWith: claude)
            return .percentage(EarRingModel.extraUsagePercent(behind: window, claudeServices: accounts) ?? window.percentage)
        }
        let ringClaude = ClaudeUsageServices.shared.service(forSession: session)
        let usage = ProviderUsages.make(claude: ringClaude, codex: codex, devin: devin)[provider]
        return NotchContentView.collapsedRingContent(isUsageEnabled: usage?.isEnabled ?? false, usage: usage)
    }
}
