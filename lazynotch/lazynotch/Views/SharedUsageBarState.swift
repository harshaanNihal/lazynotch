import Foundation

nonisolated struct SharedUsageBarState {
    let provider: AgentProvider
    let usage: QuotaPeriod?
    let isUsingExtraUsage: Bool
    let isFastMode: Bool
    let isLoading: Bool
    let error: String?
    let statusMessage: String?
    let isStale: Bool
    let recoveryAction: ClaudeUsageRecoveryAction
    let labelOverride: String?
    /// Which Claude account the usage is for, when there's more than one.
    let accountName: String?
    let isProviderSpecific: Bool
    let period: MainUsageBarPeriod

    init(
        provider: AgentProvider,
        usage: QuotaPeriod?,
        isUsingExtraUsage: Bool,
        isFastMode: Bool = false,
        isLoading: Bool,
        error: String?,
        statusMessage: String?,
        isStale: Bool,
        recoveryAction: ClaudeUsageRecoveryAction,
        labelOverride: String? = nil,
        accountName: String? = nil,
        isProviderSpecific: Bool = true,
        period: MainUsageBarPeriod = .session
    ) {
        self.provider = provider
        self.usage = usage
        self.isUsingExtraUsage = isUsingExtraUsage
        self.isFastMode = isFastMode
        self.isLoading = isLoading
        self.error = error
        self.statusMessage = statusMessage
        self.isStale = isStale
        self.recoveryAction = recoveryAction
        self.labelOverride = labelOverride
        self.accountName = accountName
        self.isProviderSpecific = isProviderSpecific
        self.period = period
    }

    var label: String {
        if let labelOverride {
            return labelOverride
        }
        return String(localized: "\(provider.displayName) usage")
    }

    func withStatusMessage(_ message: String?) -> SharedUsageBarState {
        SharedUsageBarState(
            provider: provider, usage: usage, isUsingExtraUsage: isUsingExtraUsage, isFastMode: isFastMode,
            isLoading: isLoading, error: error, statusMessage: message, isStale: isStale,
            recoveryAction: recoveryAction, labelOverride: labelOverride, accountName: accountName,
            isProviderSpecific: isProviderSpecific, period: period
        )
    }

    static let noActiveSession = SharedUsageBarState(
        // Provider is a placeholder; isProviderSpecific=false suppresses provider-keyed UI.
        provider: .claude,
        usage: nil,
        isUsingExtraUsage: false,
        isLoading: false,
        error: nil,
        statusMessage: nil,
        isStale: false,
        recoveryAction: .none,
        labelOverride: String(localized: "Start a session to track usage"),
        isProviderSpecific: false
    )
}

extension SharedUsageBarState {
    /// The bar the panel footer shows for the sessions in view, or nil when it should not show.
    @MainActor
    static func resolve(
        activeSessions: [SessionData],
        contextSession: SessionData?,
        period: MainUsageBarPeriod,
        claudeService: ClaudeUsageService,
        claudeAccountName: String?,
        codexService: CodexUsageService,
        devinService: DevinUsageService,
        tightestWindow: UsageWindow?
    ) -> SharedUsageBarState? {
        typealias Panel = ExpandedPanelView
        guard Panel.shouldShowSharedUsageBar(contextSession: contextSession, activeSessions: activeSessions) else {
            return nil
        }
        if activeSessions.isEmpty {
            return .noActiveSession
        }

        let claudePeriod = Panel.effectiveMainUsagePeriod(
            for: period,
            sessionUsage: claudeService.currentUsage,
            weeklyUsage: claudeService.currentWeeklyUsage
        )
        let claude = Panel.includesClaudeUsage(activeSessions: activeSessions) ? SharedUsageBarState(
            provider: .claude,
            usage: Panel.mainUsage(for: claudePeriod, sessionUsage: claudeService.currentUsage, weeklyUsage: claudeService.currentWeeklyUsage),
            isUsingExtraUsage: Panel.mainUsageIsUsingExtraUsage(for: claudePeriod, isUsingExtraUsage: claudeService.isUsingExtraUsage),
            isFastMode: Panel.claudeIsFastMode(activeSessions: activeSessions),
            isLoading: claudeService.isLoading,
            error: claudeService.error,
            statusMessage: claudeService.statusMessage,
            isStale: Panel.mainUsageIsStale(
                for: claudePeriod,
                isUsageStale: claudeService.isUsageStale,
                isWeeklyUsageHeldOver: claudeService.isWeeklyUsageHeldOver
            ),
            recoveryAction: claudeService.recoveryAction,
            accountName: claudeAccountName,
            period: claudePeriod
        ) : nil

        // Codex and Devin report the same way: never loading, but with the service's own error, status and recovery.
        func quota(
            _ provider: AgentProvider,
            session: QuotaPeriod?,
            weekly: QuotaPeriod?,
            isStale: Bool,
            error: String?,
            statusMessage: String?,
            recoveryAction: ClaudeUsageRecoveryAction
        ) -> SharedUsageBarState {
            let effective = Panel.effectiveMainUsagePeriod(for: period, sessionUsage: session, weeklyUsage: weekly)
            return SharedUsageBarState(
                provider: provider,
                usage: Panel.mainUsage(for: effective, sessionUsage: session, weeklyUsage: weekly),
                isUsingExtraUsage: false,
                isLoading: false,
                error: error,
                statusMessage: statusMessage,
                isStale: isStale,
                recoveryAction: recoveryAction,
                period: effective
            )
        }
        let codex = Panel.includesCodexUsage(activeSessions: activeSessions) ? quota(
            .codex,
            session: codexService.currentUsage,
            weekly: codexService.currentWeeklyUsage,
            isStale: codexService.isUsageStale,
            error: codexService.error,
            statusMessage: codexService.statusMessage
                ?? (codexService.hasUnlimitedCredits && codexService.displayUsage == nil ? String(localized: "No spending cap") : nil),
            recoveryAction: codexService.recoveryAction
        ) : nil
        let devin = Panel.includesDevinUsage(activeSessions: activeSessions) ? quota(
            .devin,
            session: devinService.currentUsage,
            weekly: devinService.currentWeeklyUsage,
            isStale: devinService.isUsageStale,
            error: devinService.error,
            // Held figures from a closed Devin already read as stale; the detail page names why.
            statusMessage: nil,
            recoveryAction: devinService.recoveryAction
        ) : nil

        let state = Panel.sharedUsageBarState(
            contextSession: contextSession,
            claude: claude,
            codex: codex,
            devin: devin,
            lastUsedProvider: AppSettings.lastUsedAgentProvider,
            usages: ProviderUsages.make(claude: claudeService, codex: codexService, devin: devinService)
        )
        guard let note = Panel.tightestWindowNote(for: state, tightest: tightestWindow) else { return state }
        return state?.withStatusMessage(note)
    }
}

extension ExpandedPanelView {
    static func shouldShowSharedUsageBar(contextSession: SessionData?, activeSessions: [SessionData]) -> Bool {
        !activeSessions.isEmpty || contextSession == nil
    }

    static func includesClaudeUsage(activeSessions: [SessionData]) -> Bool {
        activeSessions.contains { $0.provider == .claude }
    }

    static func claudeIsFastMode(activeSessions: [SessionData]) -> Bool {
        activeSessions.contains { $0.provider == .claude && $0.isFastMode }
    }

    static func includesCodexUsage(activeSessions: [SessionData]) -> Bool {
        activeSessions.contains { $0.provider == .codex }
    }

    static func includesDevinUsage(activeSessions: [SessionData]) -> Bool {
        activeSessions.contains { $0.provider == .devin }
    }

    static func hasMixedProviderSessions(_ activeSessions: [SessionData]) -> Bool {
        Set(activeSessions.map(\.provider)).count > 1
    }

    static func sharedUsageResetLabelPrefix(
        state: SharedUsageBarState?,
        activeSessions: [SessionData],
        requestedPeriod: MainUsageBarPeriod
    ) -> String? {
        guard let state else { return nil }

        // The label always names its period: "Session resets in 3h" rather than a bare "Resets in".
        let periodName = state.period.displayName(for: state.provider)
        // A status note may name another provider's window, so the label says whose reset it is.
        let provider = hasMixedProviderSessions(activeSessions) || state.statusMessage != nil ? state.provider.displayName : nil
        switch (provider, state.accountName) {
        case (nil, nil):
            return periodName
        case let (provider?, nil):
            return String(localized: "\(provider) \(periodName.lowercased(with: .autoupdatingCurrent))", comment: "Usage bar label: provider, then the quota period in lower case, for example Claude session.")
        case let (nil, account?):
            return String(localized: "\(account) \(periodName.lowercased(with: .autoupdatingCurrent))", comment: "Usage bar label: Claude account, then the quota period in lower case, for example Work session.")
        case let (provider?, account?):
            return String(localized: "\(provider) \(account) \(periodName.lowercased(with: .autoupdatingCurrent))", comment: "Usage bar label: provider, account, then the quota period in lower case, for example Claude Work session.")
        }
    }

    /// The footer shows one provider's window; when the ring's tightest window is a fuller, different one, say so.
    static func tightestWindowNote(for state: SharedUsageBarState?, tightest: UsageWindow?) -> String? {
        guard let state, state.isProviderSpecific, state.statusMessage == nil, let usage = state.usage,
              let tightest, tightest.percentage >= 80,
              tightest.source != state.provider || tightest.percentage != usage.usagePercentage
        else { return nil }
        let percent = (Double(tightest.percentage) / 100).formatted(.percent)
        return String(localized: "\(tightest.name) at \(percent)", comment: "Usage footer note naming the fullest quota window; the arguments are the window, for example Claude weekly, and a percentage.")
    }

    // The selected period falls back to the provider's other quota when its own is missing, so the
    // bar shows live data instead of staying empty. The label follows via SharedUsageBarState.period.
    static func effectiveMainUsagePeriod(
        for period: MainUsageBarPeriod,
        sessionUsage: QuotaPeriod?,
        weeklyUsage: QuotaPeriod?
    ) -> MainUsageBarPeriod {
        switch period {
        case .session: sessionUsage == nil && weeklyUsage != nil ? .weekly : .session
        case .weekly: weeklyUsage == nil && sessionUsage != nil ? .session : .weekly
        }
    }

    static func mainUsage(
        for period: MainUsageBarPeriod,
        sessionUsage: QuotaPeriod?,
        weeklyUsage: QuotaPeriod?
    ) -> QuotaPeriod? {
        switch period {
        case .session: sessionUsage
        case .weekly: weeklyUsage
        }
    }

    // Extra usage means session quota overflow, so the badge is misleading next to a weekly percentage.
    static func mainUsageIsUsingExtraUsage(for period: MainUsageBarPeriod, isUsingExtraUsage: Bool) -> Bool {
        period == .session && isUsingExtraUsage
    }

    static func mainUsageIsStale(
        for period: MainUsageBarPeriod,
        isUsageStale: Bool,
        isWeeklyUsageHeldOver: Bool
    ) -> Bool {
        switch period {
        case .session: isUsageStale
        case .weekly: isWeeklyUsageHeldOver
        }
    }

    static func sharedUsageBarState(
        contextSession: SessionData?,
        claude: SharedUsageBarState?,
        codex: SharedUsageBarState?,
        devin: SharedUsageBarState? = nil,
        lastUsedProvider: AgentProvider = .claude,
        usages: [AgentProvider: any ProviderUsage] = ProviderUsages.live
    ) -> SharedUsageBarState? {
        let candidates = [claude, codex, devin].compactMap { $0 }
        guard candidates.count > 1 else {
            return candidates.first
        }

        if let contextProvider = contextSession?.provider,
           let contextState = candidates.first(where: { $0.provider == contextProvider }) {
            return contextState
        }

        let preferred = candidates.first { $0.provider == lastUsedProvider } ?? candidates[0]
        let fallback = candidates.first { $0.provider != preferred.provider && $0.usage != nil }
        guard let fallback else { return preferred }
        return preferredOrFallback(preferred, fallback, usages: usages)
    }

    // Only a bar with nothing at all to show swaps to the provider that has data. Loading, error,
    // status, and recovery states stay visible, and a disabled Claude keeps its connect placeholder.
    private static func preferredOrFallback(
        _ preferred: SharedUsageBarState,
        _ fallback: SharedUsageBarState,
        usages: [AgentProvider: any ProviderUsage]
    ) -> SharedUsageBarState {
        let preferredIsEnabled = usages[preferred.provider]?.isEnabled ?? false
        let hasNoFigures = preferred.usage == nil && !preferred.isLoading
        let isQuiet = preferred.error == nil && preferred.statusMessage == nil && preferred.recoveryAction == .none
        // Codex and Devin errors with no figures behind them give way to a provider that has data;
        // Claude's own error and recovery states stay put.
        let hasOnlyAnError = preferred.provider != .claude && preferred.error != nil
        let preferredIsSilentlyEmpty = hasNoFigures && (isQuiet || hasOnlyAnError)
        return preferredIsEnabled && preferredIsSilentlyEmpty && fallback.usage != nil ? fallback : preferred
    }
}

/// The quiet line on the usage page under the masthead: what is wrong (if anything), how old the figures are,
/// and the footer's Retry or Reconnect when that would help.
nonisolated struct UsageStatusLine: Equatable {
    let message: String?
    let updatedAt: Date?
    let recovery: ClaudeUsageRecoveryAction

    var showsRecovery: Bool { recovery == .retry || recovery == .reconnect }

    /// Nil when there is nothing to say: no failure, no recovery and no known update time.
    static func make(
        error: String?,
        statusMessage: String?,
        recovery: ClaudeUsageRecoveryAction,
        updatedAt: Date?
    ) -> UsageStatusLine? {
        let line = UsageStatusLine(message: error ?? statusMessage, updatedAt: updatedAt, recovery: recovery)
        return line.message == nil && line.updatedAt == nil && !line.showsRecovery ? nil : line
    }

    /// How long ago, such as "14 min. ago"; under a minute is "just now".
    static func relativeAge(_ date: Date, now: Date = Date()) -> String {
        if now.timeIntervalSince(date) < 60 { return String(localized: "just now") }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        formatter.dateTimeStyle = .numeric
        return formatter.localizedString(for: date, relativeTo: now)
    }

    static func updatedText(_ date: Date, now: Date = Date()) -> String {
        String(localized: "Updated \(relativeAge(date, now: now))", comment: "Usage page: when the figures were last read; the argument is a relative time such as 14 min. ago, or just now.")
    }

    static func costsUpdatedText(_ date: Date, now: Date = Date()) -> String {
        String(localized: "Costs updated \(relativeAge(date, now: now))", comment: "Cost chart caption: when the history was last scanned; the argument is a relative time such as 14 min. ago, or just now.")
    }
}
