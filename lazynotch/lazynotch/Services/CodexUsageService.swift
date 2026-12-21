import Foundation

nonisolated enum CodexRateLimitWindows {
    private static let weeklyWindowMinimumMinutes: Double = 1440

    static func split<Window>(
        primary: Window?,
        secondary: Window?,
        windowMinutes: (Window) -> Double?,
        resetDate: (Window) -> Date?
    ) -> (session: Window?, weekly: Window?) {
        var session: Window?
        var weekly: Window?
        var unsized: [Window] = []

        for window in [primary, secondary].compactMap({ $0 }) {
            guard let minutes = windowMinutes(window) else {
                unsized.append(window)
                continue
            }
            if minutes >= weeklyWindowMinimumMinutes {
                weekly = weekly ?? window
            } else {
                session = session ?? window
            }
        }

        if unsized.count > 1 {
            let byReset = unsized.sorted {
                (resetDate($0) ?? .distantFuture) < (resetDate($1) ?? .distantFuture)
            }
            session = byReset.first
            weekly = byReset.last
        } else if let lone = unsized.first {
            if weekly == nil {
                weekly = lone
            } else {
                session = lone
            }
        }

        return (session, weekly)
    }
}

/// Why a usage fetch produced no data, so the poller can back off and say what to do.
nonisolated enum CodexUsageFetchResult {
    case success(CodexAPIUsage)
    /// The token is expired or the server rejected it.
    case unauthorized
    case rateLimited(retryAfter: TimeInterval?)
    case failed
}

struct CodexUsageServiceDependencies {
    var loadAuth: @Sendable () -> CodexAuthRead
    var fetchAPIUsage: @Sendable (CodexAPIAuth) async -> CodexAPIUsage?
    /// When set, replaces `fetchAPIUsage` and reports why a fetch failed.
    var fetchAPIResult: (@Sendable (CodexAPIAuth) async -> CodexUsageFetchResult)? = nil
    var now: @Sendable () -> Date
    var isUsageEnabled: () -> Bool = { true }
    var setUsageEnabled: (Bool) -> Void = { _ in }
    var schedulePoll: (TimeInterval, @escaping @MainActor () -> Void) -> any UsagePollTimer = { interval, action in
        LiveUsagePollTimer(timer: Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { _ in
            Task { @MainActor in action() }
        })
    }

    static let live = CodexUsageServiceDependencies(
        loadAuth: { CodexUsageAPI.loadAuth() },
        fetchAPIUsage: { auth in
            if case let .success(usage) = await CodexUsageAPIClient.fetchLive(auth: auth) { return usage }
            return nil
        },
        fetchAPIResult: { await CodexUsageAPIClient.fetchLive(auth: $0) },
        now: { Date() },
        isUsageEnabled: { AppSettings.isCodexUsageEnabled },
        setUsageEnabled: { AppSettings.isCodexUsageEnabled = $0 }
    )
}

nonisolated enum CodexUsageAPIClient {
    static func fetchLive(auth: CodexAPIAuth) async -> CodexUsageFetchResult {
        guard !CodexUsageAPI.isAccessTokenExpired(auth.accessToken, now: Date()) else {
            return .unauthorized
        }

        let request = CodexUsageAPI.makeRequest(auth: auth)
        NetworkReceipts.note(request.url)
        guard let (body, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse else {
            return .failed
        }
        return result(statusCode: http.statusCode, retryAfterHeader: http.value(forHTTPHeaderField: "Retry-After"), body: body)
    }

    static func result(statusCode: Int, retryAfterHeader: String?, body: Data) -> CodexUsageFetchResult {
        switch statusCode {
        case 200..<300:
            guard let decoded = try? JSONDecoder().decode(CodexUsageAPIResponse.self, from: body) else { return .failed }
            return .success(CodexUsageAPI.usage(from: decoded, now: Date()))
        case 401, 403:
            return .unauthorized
        case 429:
            return .rateLimited(retryAfter: retryAfterHeader.flatMap { TimeInterval($0.trimmingCharacters(in: .whitespaces)) })
        default:
            return .failed
        }
    }
}

@MainActor
@Observable
final class CodexUsageService {
    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    static let shared = CodexUsageService()

    var currentUsage: QuotaPeriod?
    var currentWeeklyUsage: QuotaPeriod?
    var currentReviewsUsage: QuotaPeriod?
    var hasUnlimitedCredits = false
    var currentExtraCreditsUSD: Double?
    var isUsageStale = false
    /// The last fetch was rejected or the token has expired, so only signing in to Codex again will help.
    var needsSignIn = false
    /// Why the last read gave nothing, so the footer and the usage page can name it. Nil while healthy.
    private(set) var failure: Failure?
    /// When the figures last came from Codex; nil before the first read.
    private(set) var lastUpdated: Date?

    enum Failure: Equatable {
        case signedOut
        case needsSignIn
        case rateLimited
        case unreachable
    }

    var hasUsageData: Bool {
        hasUnlimitedCredits || UsageMetrics.codexHasData(usage: currentUsage, weeklyUsage: currentWeeklyUsage)
    }

    var displayUsage: QuotaPeriod? {
        currentUsage ?? currentWeeklyUsage
    }

    private static let apiUsageRefreshInterval: TimeInterval = 60
    private static let maxBackoff: TimeInterval = 900
    private var lastAPIUsageFetchAt: Date?
    private var retryNotBefore: Date?
    private var consecutiveFailures = 0
    private var currentAccountId: String?
    private var generation: UInt64 = 0
    private var isFetching = false
    private var pollTimer: (any UsagePollTimer)?
    private let dependencies: CodexUsageServiceDependencies

    convenience init() {
        self.init(dependencies: .live)
    }

    init(dependencies: CodexUsageServiceDependencies) {
        self.dependencies = dependencies
    }

    var isUsageEnabled: Bool {
        dependencies.isUsageEnabled()
    }

    /// Capture mode: sample 5-hour and weekly limits instead of reading the sign-in or calling the network.
    func applyCaptureSample() {
        currentUsage = CaptureUsageSample.quota(percent: 27, resetsInHours: 3.4)
        currentWeeklyUsage = CaptureUsageSample.quota(percent: 14, resetsInHours: 5 * 24)
        lastUpdated = Date()
    }

    func connectAndStartPolling() {
        dependencies.setUsageEnabled(true)
        startPolling()
    }

    func startPolling() {
        guard dependencies.isUsageEnabled() else {
            stopPolling()
            return
        }
        stopPolling()
        pollTimer = dependencies.schedulePoll(Self.apiUsageRefreshInterval) { [weak self] in
            Task { await self?.refreshFromAPI() }
        }
        Task { await refreshFromAPI() }
    }

    func stopPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    func refreshFromAPI() async {
        guard dependencies.isUsageEnabled() else { return }
        let auth: CodexAPIAuth
        switch dependencies.loadAuth() {
        case let .authenticated(value):
            auth = value
        case .signedOut:
            clear()
            failure = .signedOut
            return
        case .apiKey:
            clear()
            return
        case .unavailable:
            discardExpiredUsage()
            isUsageStale = hasUsageData
            return
        }
        guard let accountId = auth.accountId, !accountId.isEmpty else { return }
        if accountId != currentAccountId {
            clear()
            currentAccountId = accountId
        }

        let now = dependencies.now()
        discardExpiredUsage()
        guard !isFetching else { return }
        if let last = lastAPIUsageFetchAt, now.timeIntervalSince(last) < Self.apiUsageRefreshInterval {
            return
        }
        if let retryNotBefore, now < retryNotBefore { return }

        isFetching = true
        lastAPIUsageFetchAt = now
        let requestGeneration = generation
        defer {
            if generation == requestGeneration { isFetching = false }
        }
        let result: CodexUsageFetchResult
        if let fetchAPIResult = dependencies.fetchAPIResult {
            result = await fetchAPIResult(auth)
        } else if let usage = await dependencies.fetchAPIUsage(auth) {
            result = .success(usage)
        } else {
            result = .failed
        }
        guard generation == requestGeneration else { return }
        switch dependencies.loadAuth() {
        case let .authenticated(latest):
            guard latest.accountId == accountId else {
                clear()
                return
            }
        case .signedOut:
            clear()
            failure = .signedOut
            return
        case .apiKey:
            clear()
            return
        case .unavailable:
            break
        }
        guard case let .success(fetched) = result else {
            recordFailure(result, at: dependencies.now())
            isUsageStale = hasUsageData
            return
        }
        consecutiveFailures = 0
        retryNotBefore = nil
        needsSignIn = false
        failure = nil

        let observedAt = dependencies.now()
        currentUsage = unexpiredOnly(fetched.session, now: observedAt)
        if let sessionUsage = currentUsage { UsagePaceStore.shared.record(key: AgentProvider.codex.rawValue, percent: Double(sessionUsage.usagePercentage), at: observedAt) }
        currentWeeklyUsage = unexpiredOnly(fetched.weekly, now: observedAt)
        currentReviewsUsage = unexpiredOnly(fetched.reviews, now: observedAt)
        hasUnlimitedCredits = fetched.hasUnlimitedCredits
        currentExtraCreditsUSD = fetched.creditsBalance.map { $0 * CodexUsageAPI.creditUSDRate }
        isUsageStale = false
        lastUpdated = observedAt
    }

    /// Asks again now, past any back-off, for the Retry button.
    func retryNow() {
        retryNotBefore = nil
        lastAPIUsageFetchAt = nil
        Task { await refreshFromAPI() }
    }

    func clear() {
        generation &+= 1
        isFetching = false
        currentAccountId = nil
        currentUsage = nil
        currentWeeklyUsage = nil
        currentReviewsUsage = nil
        currentExtraCreditsUSD = nil
        hasUnlimitedCredits = false
        lastAPIUsageFetchAt = nil
        retryNotBefore = nil
        consecutiveFailures = 0
        needsSignIn = false
        failure = nil
        lastUpdated = nil
        isUsageStale = false
    }

    /// Waits the server's `Retry-After`, else doubles from one poll interval up to `maxBackoff`; a rejected
    /// token needs the user rather than a wait, so it keeps the normal poll rhythm.
    private func recordFailure(_ result: CodexUsageFetchResult, at now: Date) {
        switch result {
        case .unauthorized:
            needsSignIn = true
            failure = .needsSignIn
        case let .rateLimited(retryAfter):
            failure = .rateLimited
            retryNotBefore = now.addingTimeInterval(min(max(retryAfter ?? backoffDelay(), Self.apiUsageRefreshInterval), Self.maxBackoff))
            consecutiveFailures += 1
        case .failed, .success:
            failure = .unreachable
            retryNotBefore = now.addingTimeInterval(backoffDelay())
            consecutiveFailures += 1
        }
    }

    private func backoffDelay() -> TimeInterval {
        min(Self.apiUsageRefreshInterval * pow(2, Double(consecutiveFailures)), Self.maxBackoff)
    }

    private func discardExpiredUsage() {
        let now = dependencies.now()
        currentUsage = unexpiredOnly(currentUsage, now: now)
        currentWeeklyUsage = unexpiredOnly(currentWeeklyUsage, now: now)
        currentReviewsUsage = unexpiredOnly(currentReviewsUsage, now: now)
        if !hasUsageData {
            isUsageStale = false
        }
    }

    private func unexpiredOnly(_ usage: QuotaPeriod?, now: Date) -> QuotaPeriod? {
        guard let resetDate = usage?.resetDate, resetDate <= now else { return usage }
        return nil
    }
}

extension CodexUsageService {
    private var failureText: String? {
        switch failure {
        case .signedOut: String(localized: "Sign in to Codex to see usage")
        case .needsSignIn: String(localized: "Codex needs you to sign in again")
        case .rateLimited: String(localized: "Codex is limiting usage checks, retrying shortly")
        case .unreachable: String(localized: "Couldn't reach Codex")
        case nil: nil
        }
    }

    /// The failure as the bar's error: only while there is nothing else to show.
    var error: String? { hasUsageData ? nil : failureText }
    /// The failure beside figures already held, which are then stale.
    var statusMessage: String? { hasUsageData ? failureText : nil }

    var recoveryAction: ClaudeUsageRecoveryAction {
        switch failure {
        case .signedOut, .needsSignIn: .reconnect
        case .rateLimited, .unreachable: .retry
        case nil: .none
        }
    }
}

extension CodexUsageService: ProviderUsage {
    var isEnabled: Bool { isUsageEnabled }
    var headline: QuotaPeriod? { currentUsage ?? currentWeeklyUsage }
    var isUnlimited: Bool { hasUnlimitedCredits }
    var windows: [UsageWindow] {
        guard isUsageEnabled else { return [] }
        return UsageWindow.windows(.codex, [
            (String(localized: "Session"), false, currentUsage, isUsageStale),
            (String(localized: "Weekly"), true, currentWeeklyUsage, isUsageStale),
        ])
    }
}
