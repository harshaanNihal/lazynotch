import SwiftUI

/// One quota window of one provider, as the closed-notch ring and the Usage limits strip compare them.
struct UsageWindow: Equatable {
    enum Source: Hashable {
        case provider(AgentProvider)
        case antigravity

        var displayName: String {
            switch self {
            case .provider(let provider): provider.displayName
            case .antigravity: "Antigravity"
            }
        }

        @MainActor
        var dotColor: Color {
            let palette = ThemeStore.shared.resolved.palette
            let raw: Color = switch self {
            case .provider(let provider): provider.accentColor
            case .antigravity: TerminalColors.antigravityAccent
            }
            guard ChartPalette.isLight(palette) else { return raw }
            return ThemePalette.darkened(raw, against: palette.ground, targetContrast: ChartPalette.minimumMarkContrast)
        }
    }

    let source: Source
    let title: String
    let isWeekly: Bool
    let period: QuotaPeriod
    let isStale: Bool

    var percentage: Int { period.usagePercentage }

    /// "Claude weekly", "Codex session".
    var name: String {
        String(localized: "\(source.displayName) \(title.lowercased(with: .autoupdatingCurrent))", comment: "A quota window's name: provider, then the period in lower case, for example Claude weekly.")
    }

    /// "Claude weekly · 95% · resets Fri 11:09 · in 2d"
    func tooltip(now: Date = Date()) -> String {
        [name, "\(percentage)%", Self.resetClause(period, now: now)].compactMap { $0 }.joined(separator: " · ")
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
        return tied.first { $0.source == .provider(preferring) } ?? tied.first
    }

    /// Every window the services hold. A disabled or empty service contributes nothing.
    @MainActor
    static func all(
        claude: [ClaudeUsageService],
        codex: CodexUsageService?,
        devin: DevinUsageService?,
        antigravity: AntigravityUsageStore?
    ) -> [UsageWindow] {
        var windows: [UsageWindow] = []
        func add(_ source: Source, _ title: String, weekly: Bool, _ period: QuotaPeriod?, stale: Bool) {
            guard let period else { return }
            windows.append(UsageWindow(source: source, title: title, isWeekly: weekly, period: period, isStale: stale))
        }
        for service in claude {
            add(.provider(.claude), String(localized: "Session"), weekly: false, service.currentUsage, stale: service.isUsageStale)
            add(.provider(.claude), String(localized: "Weekly"), weekly: true, service.currentWeeklyUsage, stale: service.isWeeklyUsageHeldOver)
            add(.provider(.claude), service.currentModelUsageName ?? String(localized: "Model"), weekly: true,
                service.currentModelUsage, stale: service.isWeeklyUsageHeldOver)
        }
        if let codex, codex.isUsageEnabled {
            add(.provider(.codex), String(localized: "Session"), weekly: false, codex.currentUsage, stale: codex.isUsageStale)
            add(.provider(.codex), String(localized: "Weekly"), weekly: true, codex.currentWeeklyUsage, stale: codex.isUsageStale)
        }
        if let devin {
            add(.provider(.devin), String(localized: "Daily"), weekly: false, devin.currentUsage, stale: devin.isUsageStale)
            add(.provider(.devin), String(localized: "Weekly"), weekly: true, devin.currentWeeklyUsage, stale: devin.isUsageStale)
        }
        for window in antigravity?.status?.quotas ?? [] {
            let expired = window.period.resetDate.map { $0 <= Date() } ?? false
            add(.antigravity, window.title, weekly: window.name.contains("weekly") || window.name.contains("7d"),
                window.period, stale: expired)
        }
        return windows
    }

    /// The fullest fresh window across every provider and enabled Claude account. `defaultClaude` stands in for the default account.
    @MainActor
    static func tightest(
        defaultClaude: ClaudeUsageService,
        codex: CodexUsageService?,
        devin: DevinUsageService?,
        preferring: AgentProvider
    ) -> UsageWindow? {
        let accounts = ClaudeAccountStore.shared
        let claude = accounts.accounts.filter(\.isNotchiEnabled).map { account -> ClaudeUsageService in
            let usageAccount = accounts.usageAccount(for: account)
            return usageAccount == .default ? defaultClaude : ClaudeUsageServices.shared.service(for: usageAccount)
        }
        return tightest(
            all(
                claude: claude.isEmpty ? [defaultClaude] : claude,
                codex: codex,
                devin: devin,
                antigravity: AntigravityUsageStore.shared
            ),
            preferring: preferring
        )
    }
}

/// What the closed-notch ring shows. One rule for the view and for `NotchPanelManager`'s idle-compaction check,
/// so the notch never compacts away a ring the view would draw.
enum CollapsedRing {
    /// The fullest fresh window across every provider, account and Antigravity; failing that, the ring provider's
    /// own usage, including "unlimited". `session` is the one the ring follows, `nil` when idle.
    @MainActor
    static func content(
        for session: SessionData?,
        claude: ClaudeUsageService = .shared,
        codex: CodexUsageService = .shared,
        devin: DevinUsageService = .shared
    ) -> NotchContentView.CollapsedRingContent? {
        guard AppSettings.isUsageEnabled else { return nil }
        let provider = NotchContentView.collapsedRingProvider(
            spriteSession: session, effectiveSession: nil, lastUsedProvider: AppSettings.lastUsedAgentProvider
        )
        if let window = UsageWindow.tightest(defaultClaude: claude, codex: codex, devin: devin, preferring: provider) {
            return .percentage(window.percentage)
        }
        let ringClaude = ClaudeUsageServices.shared.service(forSession: session)
        return NotchContentView.collapsedRingContent(
            isUsageEnabled: true,
            provider: provider,
            claudeUsage: ringClaude.currentUsage,
            codexSessionUsage: codex.currentUsage,
            codexWeeklyUsage: codex.currentWeeklyUsage,
            codexHasUnlimitedCredits: codex.hasUnlimitedCredits,
            devinDailyUsage: devin.currentUsage,
            devinWeeklyUsage: devin.currentWeeklyUsage,
            devinHasNoQuota: devin.hasNoQuota
        )
    }
}
