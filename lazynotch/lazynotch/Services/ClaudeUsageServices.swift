import Foundation

/// One usage service per Claude account running lazynotch. The default account keeps the shared
/// service; the others are created as accounts are switched on and dropped when switched off.
@MainActor
final class ClaudeUsageServices {
    static let shared = ClaudeUsageServices()

    let defaultService: ClaudeUsageService
    private let isUsageEnabled: () -> Bool
    private let isAccountExcluded: (ClaudeUsageAccount) -> Bool
    private let makeService: @MainActor (ClaudeUsageAccount) -> ClaudeUsageService
    var services: [ClaudeUsageAccount: ClaudeUsageService] = [:]
    /// Accounts with lazynotch on; a view can still look up a switched-off account, but it isn't polled.
    private var accountsWithLazyNotch: Set<ClaudeUsageAccount> = []

    init(
        defaultService: ClaudeUsageService = .shared,
        isUsageEnabled: @escaping () -> Bool = { AppSettings.isUsageEnabled },
        isAccountExcluded: @escaping (ClaudeUsageAccount) -> Bool = {
            ClaudeUsageServiceDependencies.isAccountExcluded($0)
        },
        makeService: @escaping @MainActor (ClaudeUsageAccount) -> ClaudeUsageService = {
            ClaudeUsageService(dependencies: .live(for: $0))
        }
    ) {
        self.defaultService = defaultService
        self.isUsageEnabled = isUsageEnabled
        self.isAccountExcluded = isAccountExcluded
        self.makeService = makeService
    }

    /// The default account's service, or every account with lazynotch on. `defaultOverride` stands in for the default.
    func enabledServices(
        replacingDefaultWith defaultOverride: ClaudeUsageService? = nil,
        accounts: ClaudeAccountStore = .shared
    ) -> [ClaudeUsageService] {
        let fallback = defaultOverride ?? defaultService
        let enabled = accounts.accounts.filter(\.isLazyNotchEnabled).map { account -> ClaudeUsageService in
            let usageAccount = accounts.usageAccount(for: account)
            return usageAccount == .default ? fallback : service(for: usageAccount)
        }
        return enabled.isEmpty ? [fallback] : enabled
    }

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    var trackedAccounts: Set<ClaudeUsageAccount> {
        Set(services.keys)
    }

    func service(for account: ClaudeUsageAccount) -> ClaudeUsageService {
        if account == .default { return defaultService }
        if let service = services[account] { return service }
        let service = makeService(account)
        services[account] = service
        if CaptureMode.isOn { service.applyCaptureSample(fiveHourPercent: 61, weeklyPercent: 33) }
        if accountsWithLazyNotch.contains(account), isUsageEnabled() { service.startPolling() }
        return service
    }

    func sync(with accounts: [ClaudeUsageAccount]) {
        let wanted = Set(accounts).subtracting([.default]).filter { !isAccountExcluded($0) }
        for (account, service) in services where !wanted.contains(account) {
            service.stopPolling()
            services[account] = nil
        }
        let added = wanted.subtracting(accountsWithLazyNotch)
        accountsWithLazyNotch = wanted
        for account in added {
            if let existing = services[account] {
                if isUsageEnabled() { existing.startPolling() }
            } else {
                _ = service(for: account)
            }
        }
    }

    /// The usage service for a Claude session's account, or the most recently active account when
    /// there's no Claude session; the default account's service when it has none.
    func service(forSession session: SessionData?, accounts: ClaudeAccountStore = .shared) -> ClaudeUsageService {
        guard let account = account(forSession: session, accounts: accounts),
              !accounts.isExcluded(account) else { return defaultService }
        let usageAccount = accounts.usageAccount(for: account)
        return usageAccount == .default ? defaultService : service(for: usageAccount)
    }

    /// The account name to show next to Claude usage, only when more than one account is on.
    func accountName(forSession session: SessionData?, accounts: ClaudeAccountStore = .shared) -> String? {
        guard accounts.showsAccountBadges else { return nil }
        return account(forSession: session, accounts: accounts)?.name
    }

    /// The Claude account a session belongs to, or the most recently active one without a Claude session.
    func account(forSession session: SessionData?, accounts: ClaudeAccountStore = .shared) -> ClaudeAccount? {
        if let session, session.provider == .claude {
            return accounts.account(forSessionDirectory: session.claudeConfigDirectory)
        }
        return accounts.mostRecentlyActiveAccount
    }

    /// Covers the accounts other than the default, whose shared service is driven directly.
    func startPolling(afterSystemWake: Bool = false) {
        guard isUsageEnabled() else { return }
        pollingServices.forEach { $0.startPolling(afterSystemWake: afterSystemWake) }
    }

    /// Connects every account with fresh credentials, so a login fixed since the last failure is picked up.
    /// The default goes first: connecting it turns the usage switch on, which the other accounts check.
    func connectAndStartPolling() {
        defaultService.connectAndStartPolling()
        pollingServices.forEach { $0.connectAndStartPolling() }
    }

    /// Whether the default account or any account with lazynotch on has connected usage.
    var isAnyAccountConnected: Bool {
        defaultService.isConnected || pollingServices.contains { $0.isConnected }
    }

    private var pollingServices: [ClaudeUsageService] {
        services.compactMap { accountsWithLazyNotch.contains($0.key) ? $0.value : nil }
    }

    func stopPolling() {
        defaultService.stopPolling()
        services.values.forEach { $0.stopPolling() }
    }

    /// A resume trigger only acts on a service waiting for Claude Code, so every account can get it.
    func handleClaudeResumeTrigger(_ trigger: ClaudeUsageResumeTrigger) {
        defaultService.handleClaudeResumeTrigger(trigger)
        services.values.forEach { $0.handleClaudeResumeTrigger(trigger) }
    }
}

extension ClaudeUsageServices: ProviderUsage {
    var isEnabled: Bool { isUsageEnabled() }
    var windows: [UsageWindow] { enabledServices().flatMap(\.windows) }
    /// The ring reads the account of its own session through `service(forSession:)`; with none it follows the default.
    var headline: QuotaPeriod? { defaultService.currentUsage }
}
