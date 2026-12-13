import AppKit

@MainActor
@Observable
final class DevinUsageService {
    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    static let shared = DevinUsageService()

    var currentUsage: QuotaPeriod?
    var currentWeeklyUsage: QuotaPeriod?
    var planName: String?
    var hasNoQuota = false
    var isUsageStale = false
    /// The usage database is there but could not be read. Not set when Devin simply isn't installed.
    private(set) var isUnreadable = false
    /// Reads in a row that failed with the database present; a single busy sqlite read is not an error.
    private var unreadablePolls = 0
    private static let unreadablePollsBeforeError = 2
    /// When the figures were last read; nil before the first read.
    private(set) var lastUpdated: Date?

    var hasUsageData: Bool {
        currentUsage != nil || currentWeeklyUsage != nil || hasNoQuota
    }

    var noQuotaLabel: String {
        let quota = String(localized: "No daily or weekly quota")
        guard let planName else { return quota }
        return "\(String(localized: "\(planName) plan")) · \(quota)"
    }

    static let desktopBundleIdentifier = "com.exafunction.windsurf"

    private static let refreshInterval: TimeInterval = 60
    private let readUsage: @Sendable (Date) -> DevinUsage?
    private let now: @Sendable () -> Date
    private let hasDatabase: @Sendable () -> Bool
    private let isDesktopRunning: @MainActor () -> Bool
    private var pollTimer: Timer?
    private var isRefreshing = false

    init(
        readUsage: @escaping @Sendable (Date) -> DevinUsage? = { DevinUsageReader.readUsage(now: $0) },
        now: @escaping @Sendable () -> Date = { Date() },
        hasDatabase: @escaping @Sendable () -> Bool = {
            FileManager.default.fileExists(atPath: DevinUsageReader.stateDatabaseURL.path)
        },
        isDesktopRunning: @escaping @MainActor () -> Bool = {
            !NSRunningApplication.runningApplications(withBundleIdentifier: DevinUsageService.desktopBundleIdentifier).isEmpty
        }
    ) {
        self.readUsage = readUsage
        self.now = now
        self.hasDatabase = hasDatabase
        self.isDesktopRunning = isDesktopRunning
    }

    func startPolling() {
        stopPolling()
        pollTimer = Timer.scheduledTimer(withTimeInterval: Self.refreshInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        Task { await refresh() }
    }

    func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let observedAt = now()
        let readUsage = readUsage
        let hasDatabase = hasDatabase
        let (usage, databaseExists) = await Task.detached(priority: .utility) { (readUsage(observedAt), hasDatabase()) }.value

        currentUsage = usage?.daily
        if let daily = currentUsage { UsagePaceStore.shared.record(key: AgentProvider.devin.rawValue, percent: Double(daily.usagePercentage), at: observedAt) }
        currentWeeklyUsage = usage?.weekly
        planName = usage?.planName
        hasNoQuota = usage?.hasNoQuota ?? false
        isUsageStale = hasUsageData && !isDesktopRunning()
        isUnreadable = usage == nil && databaseExists
        unreadablePolls = isUnreadable ? unreadablePolls + 1 : 0
        if usage != nil { lastUpdated = observedAt }
    }

    /// Reads again now, for the Retry button.
    func retryNow() {
        Task { await refresh() }
    }
}

extension DevinUsageService {
    /// The usage the bar shows nothing for: the database is there, but nothing could be read from it.
    var error: String? {
        isUnreadable && unreadablePolls >= Self.unreadablePollsBeforeError && !hasUsageData ? String(localized: "Couldn't read Devin usage") : nil
    }

    /// Held figures from before Devin closed: they only refresh while the desktop app runs.
    var statusMessage: String? {
        isUsageStale ? String(localized: "Open Devin to refresh usage") : nil
    }

    var recoveryAction: ClaudeUsageRecoveryAction {
        error == nil ? .none : .retry
    }
}

extension DevinUsageService: ProviderUsage {
    var isEnabled: Bool { true }
    var headline: QuotaPeriod? { currentUsage ?? currentWeeklyUsage }
    var isUnlimited: Bool { hasNoQuota }
    var windows: [UsageWindow] {
        UsageWindow.windows(.devin, [
            (String(localized: "Daily"), false, currentUsage, isUsageStale),
            (String(localized: "Weekly"), true, currentWeeklyUsage, isUsageStale),
        ])
    }
}
