import SwiftUI

/// The usage bar under the panel's content, for the provider the sessions in view are using.
struct PanelUsageFooter: View {
    let sessionStore: SessionStore
    let usageService: ClaudeUsageService
    let codexUsageService: CodexUsageService
    let devinUsageService: DevinUsageService
    /// The session whose account and provider the bar follows: the hovered one, else the selected one.
    let contextSession: SessionData?
    let claudeAccounts: [UsageDetailView.ClaudeAccountUsage]
    let tightestWindow: UsageWindow?
    @Binding var pendingConfirmation: AgentProvider?
    let onOpenDetail: () -> Void
    @AppStorage(AppSettings.mainUsageBarPeriodKey) private var mainUsageBarPeriodRaw = MainUsageBarPeriod.session.rawValue
    @AppStorage(ExtensionID.spend.key) private var spendOn = false

    /// The Claude usage for the account being looked at, else the most recently active one.
    private var claudeUsageService: ClaudeUsageService {
        ClaudeUsageServices.shared.service(forSession: contextSession)
    }

    /// Counted like the usage page does: accounts running lazynotch, else the default store.
    private var hasClaudeCostData: Bool {
        guard spendOn else { return false }
        return claudeAccounts.isEmpty
            ? !CostHistoryStore.shared.buckets.isEmpty
            : claudeAccounts.contains { $0.cost?.buckets.isEmpty == false }
    }

    private var hasUsageDetailData: Bool {
        usageService.hasUsageData || claudeUsageService.hasUsageData
            || codexUsageService.hasUsageData || devinUsageService.hasUsageData
            || hasClaudeCostData
            || (spendOn && (!CostHistoryStore.sharedCodex.buckets.isEmpty || !CostHistoryStore.sharedDevin.buckets.isEmpty))
            || AntigravityUsageStore.shared.isShown
    }

    private var usages: [AgentProvider: any ProviderUsage] {
        ProviderUsages.make(claude: claudeUsageService, codex: codexUsageService, devin: devinUsageService)
    }

    var body: some View {
        let activeSessions = sessionStore.sortedSessions
        let period = AppSettings.mainUsageBarPeriod(fromRaw: mainUsageBarPeriodRaw)
        let state = SharedUsageBarState.resolve(
            activeSessions: activeSessions,
            contextSession: contextSession,
            period: period,
            claudeService: claudeUsageService,
            claudeAccountName: ClaudeUsageServices.shared.accountName(forSession: contextSession),
            codexService: codexUsageService,
            devinService: devinUsageService,
            tightestWindow: tightestWindow
        )
        if let state {
            UsageBarView(
                usage: state.usage,
                hasUnlimitedCredits: state.isProviderSpecific && usages[state.provider]?.isUnlimited == true,
                unlimitedLabel: state.provider == .devin ? devinUsageService.noQuotaLabel : String(localized: "No spending cap"),
                isUsingExtraUsage: state.isUsingExtraUsage,
                isFastMode: state.isFastMode,
                isLoading: state.isLoading,
                error: state.error,
                statusMessage: state.statusMessage,
                isStale: state.isStale,
                recoveryAction: state.recoveryAction,
                label: state.label,
                resetLabelPrefix: ExpandedPanelView.sharedUsageResetLabelPrefix(
                    state: state,
                    activeSessions: activeSessions,
                    requestedPeriod: period
                ),
                paceKey: state.provider == .claude ? UsagePaceStore.claudeKey(for: claudeUsageService) : state.provider.rawValue,
                compact: false,
                isEnabled: state.isProviderSpecific ? usages[state.provider]?.isEnabled ?? false : true,
                connectPrompt: state.provider == .codex ? "Click to show Codex usage" : "Click to show Claude usage",
                onConnect: connectHandler(for: state),
                onRetry: retryHandler(for: state),
                // Only the account on the bar: reloading every account would blank numbers nobody doubted.
                onReload: state.provider == .claude && state.isProviderSpecific ? { claudeUsageService.reloadAccount() } : nil,
                onOpenDetail: hasUsageDetailData ? onOpenDetail : nil,
                periodLength: state.period.length(for: state.provider)
            )
        }
    }

    private func retryHandler(for state: SharedUsageBarState) -> (() -> Void)? {
        guard state.isProviderSpecific else { return nil }
        switch state.provider {
        case .claude: return { claudeUsageService.retryNow() }
        case .codex: return { codexUsageService.retryNow() }
        case .devin: return { devinUsageService.retryNow() }
        case .cursor, .opencode, .gemini, .copilot, .antigravity: return nil
        }
    }

    private func connectHandler(for state: SharedUsageBarState) -> (() -> Void)? {
        guard state.isProviderSpecific else { return nil }
        switch state.provider {
        case .claude:
            return {
                if AppSettings.isUsageEnabled {
                    ClaudeUsageServices.shared.connectAndStartPolling()
                } else {
                    pendingConfirmation = .claude
                }
            }
        case .codex:
            return {
                if AppSettings.isCodexUsageEnabled {
                    CodexUsageService.shared.connectAndStartPolling()
                } else {
                    pendingConfirmation = .codex
                }
            }
        case .devin, .cursor, .opencode, .gemini, .copilot, .antigravity:
            return nil
        }
    }
}
