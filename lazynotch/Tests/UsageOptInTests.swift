import Foundation
import XCTest
@testable import lazynotch

@MainActor
final class UsageOptInTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "UsageOptInTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testClaudeStartPollingDoesNotReadKeychainOrEnableUsageWhenDisabled() async {
        var keychainReads = 0
        var fetchCalls = 0
        var enabledWrites: [Bool] = []

        let dependencies = ClaudeUsageServiceDependencies(
            fetchUsage: { _ in
                fetchCalls += 1
                return (Data(), HTTPURLResponse())
            },
            getOAuthTokenFromEnvironment: { nil },
            getCachedOAuthToken: { nil },
            getOAuthCredentials: { _ in
                keychainReads += 1
                return ClaudeOAuthCredentials(accessToken: "token", expiresAt: nil, scopes: ["user:profile"])
            },
            cacheOAuthToken: { _ in },
            refreshAccessTokenSilently: { nil },
            clearCachedOAuthToken: {},             forgetCredentialReads: {},
            loadRecoverySnapshot: { nil },
            saveRecoverySnapshot: { _ in },
            clearRecoverySnapshot: {},
            resolveUserAgent: { "claude-code/2.1.77" },
            pollJitter: { 0 },
            now: { Date() },
            schedulePoll: { _, _ in InertUsageOptInTimer() },
            isUsageEnabled: { false },
            setUsageEnabled: { enabledWrites.append($0) },
            loadExtraUsageObservation: { nil },
            saveExtraUsageObservation: { _ in }
        )

        let service = ClaudeUsageService(dependencies: dependencies)
        service.startPolling()
        await Task.yield()
        await Task.yield()

        XCTAssertEqual(keychainReads, 0)
        XCTAssertEqual(fetchCalls, 0)
        XCTAssertTrue(enabledWrites.isEmpty)
    }

    func testClaudeSuccessfulFetchDoesNotSetUsageEnabledWhenUsageIsOff() async throws {
        var isEnabled = false
        let payload = try JSONSerialization.data(withJSONObject: [
            "five_hour": ["utilization": 25.0, "resets_at": "2099-01-01T01:00:00Z"],
        ])
        let response = HTTPURLResponse(
            url: URL(string: "https://api.anthropic.com/api/oauth/usage")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!

        let dependencies = ClaudeUsageServiceDependencies(
            fetchUsage: { _ in (payload, response) },
            getOAuthTokenFromEnvironment: { nil },
            getCachedOAuthToken: { nil },
            getOAuthCredentials: { _ in nil },
            cacheOAuthToken: { _ in },
            refreshAccessTokenSilently: { nil },
            clearCachedOAuthToken: {},             forgetCredentialReads: {},
            loadRecoverySnapshot: { nil },
            saveRecoverySnapshot: { _ in },
            clearRecoverySnapshot: {},
            resolveUserAgent: { "claude-code/2.1.77" },
            pollJitter: { 0 },
            now: { Date() },
            schedulePoll: { _, _ in InertUsageOptInTimer() },
            isUsageEnabled: { isEnabled },
            setUsageEnabled: { isEnabled = $0 },
            loadExtraUsageObservation: { nil },
            saveExtraUsageObservation: { _ in }
        )

        let service = ClaudeUsageService(dependencies: dependencies)
        await service.performFetch(with: "token")

        XCTAssertFalse(isEnabled)
    }

    func testCodexUsageServiceDoesNotReadAuthOrFetchWhenDisabled() async {
        var authReads = 0
        var fetchCalls = 0
        var enabled = false

        let service = CodexUsageService(dependencies: CodexUsageServiceDependencies(
            loadAuth: {
                authReads += 1
                return .authenticated(CodexAPIAuth(accessToken: "token", accountId: "acct"))
            },
            fetchAPIUsage: { _ in
                fetchCalls += 1
                return CodexAPIUsage(session: QuotaPeriod(utilization: 10, resetDate: nil))
            },
            now: { Date() },
            isUsageEnabled: { enabled },
            setUsageEnabled: { enabled = $0 },
            schedulePoll: { _, _ in InertUsageOptInTimer() }
        ))

        service.startPolling()
        await service.refreshFromAPI()

        XCTAssertEqual(authReads, 0)
        XCTAssertEqual(fetchCalls, 0)

        service.connectAndStartPolling()
        await Task.yield()
        await Task.yield()

        XCTAssertTrue(enabled)
        XCTAssertGreaterThan(authReads, 0)
        XCTAssertEqual(fetchCalls, 1)
    }

    func testCodexUsageSettingDefaultsFalseForNewInstallsAndTrueWhenAbsentWithPriorDefaults() {
        XCTAssertFalse(AppSettings.isCodexUsageEnabled(in: defaults, domainName: suiteName))

        AppSettings.registerDefaults(in: defaults, domainName: suiteName)
        defaults.set(true, forKey: LegacyCleanup.completedKey)
        XCTAssertFalse(AppSettings.isCodexUsageEnabled(in: defaults, domainName: suiteName))

        let upgradeSuite = "UsageOptInTests-upgrade-\(UUID().uuidString)"
        let upgradeDefaults = UserDefaults(suiteName: upgradeSuite)!
        defer { upgradeDefaults.removePersistentDomain(forName: upgradeSuite) }

        upgradeDefaults.set(true, forKey: LegacyCleanup.completedKey)
        XCTAssertTrue(AppSettings.isCodexUsageEnabled(in: upgradeDefaults, domainName: upgradeSuite))

        upgradeDefaults.set(false, forKey: AppSettings.isCodexUsageEnabledKey)
        XCTAssertFalse(AppSettings.isCodexUsageEnabled(in: upgradeDefaults, domainName: upgradeSuite))
    }

    func testSharedUsageBarRespectsCodexUsageSetting() {
        func codex(enabled: Bool) -> CodexUsageService {
            CodexUsageService(dependencies: CodexUsageServiceDependencies(
                loadAuth: { .signedOut }, fetchAPIUsage: { _ in nil }, now: { Date() }, isUsageEnabled: { enabled }
            ))
        }
        XCTAssertFalse(codex(enabled: false).isEnabled)
        XCTAssertTrue(codex(enabled: true).isEnabled)
    }

    func testExcludedDefaultAccountNeverReadsCredentialsEvenOnConnect() async {
        let excludedDefaultDir = URL(fileURLWithPath: "/tmp/usage-optin-\(UUID().uuidString)/.claude", isDirectory: true)
        let excludedKey = ClaudeAccountStore.key(for: excludedDefaultDir)
        defaults.set([excludedKey], forKey: ClaudeAccountStore.excludedAccountsKey)

        var globalEnabled = false
        var dependencies = ClaudeUsageServiceDependencies.live(
            for: .default,
            defaults: defaults,
            isGlobalUsageEnabled: { globalEnabled },
            setGlobalUsageEnabled: { globalEnabled = $0 },
            hasOtherAccountsWithLazyNotch: { false },
            defaultAccountDirectory: { excludedDefaultDir }
        )

        var credentialReads = 0
        dependencies.getOAuthTokenFromEnvironment = { nil }
        dependencies.getCachedOAuthToken = { nil }
        dependencies.getOAuthCredentials = { _ in
            credentialReads += 1
            return ClaudeOAuthCredentials(accessToken: "secret", expiresAt: nil, scopes: ["user:profile"])
        }

        let service = ClaudeUsageService(dependencies: dependencies)
        service.connectAndStartPolling()
        await Task.yield()
        await Task.yield()

        XCTAssertFalse(service.isUsageEnabled)
        XCTAssertEqual(credentialReads, 0)
    }

    func testClaudeUsageServicesSkipsExcludedAccounts() async {
        let workAccount = ClaudeUsageAccount(
            credentialsService: "Claude Code-credentials-18cc900a",
            storageSuffix: "18cc900a"
        )
        let personalAccount = ClaudeUsageAccount(
            credentialsService: "Claude Code-credentials-b1b2c3d4",
            storageSuffix: "b1b2c3d4"
        )
        var created: [ClaudeUsageAccount] = []

        let defaultService = ClaudeUsageService(dependencies: inertDependencies(isEnabled: false))
        let registry = ClaudeUsageServices(
            defaultService: defaultService,
            isUsageEnabled: { true },
            isAccountExcluded: { $0 == workAccount },
            makeService: { account in
                created.append(account)
                return ClaudeUsageService(dependencies: self.inertDependencies(isEnabled: true))
            }
        )

        registry.sync(with: [.default, workAccount, personalAccount])

        XCTAssertEqual(created, [personalAccount])
        XCTAssertEqual(registry.trackedAccounts, [personalAccount])
    }

    private func inertDependencies(isEnabled: Bool) -> ClaudeUsageServiceDependencies {
        ClaudeUsageServiceDependencies(
            fetchUsage: { _ in throw URLError(.notConnectedToInternet) },
            getOAuthTokenFromEnvironment: { nil },
            getCachedOAuthToken: { nil },
            getOAuthCredentials: { _ in nil },
            cacheOAuthToken: { _ in },
            refreshAccessTokenSilently: { nil },
            clearCachedOAuthToken: {},             forgetCredentialReads: {},
            loadRecoverySnapshot: { nil },
            saveRecoverySnapshot: { _ in },
            clearRecoverySnapshot: {},
            resolveUserAgent: { nil },
            pollJitter: { 0 },
            now: { Date() },
            schedulePoll: { _, _ in InertUsageOptInTimer() },
            isUsageEnabled: { isEnabled },
            setUsageEnabled: { _ in },
            loadExtraUsageObservation: { nil },
            saveExtraUsageObservation: { _ in }
        )
    }
}

private struct InertUsageOptInTimer: UsagePollTimer {
    func invalidate() {}
}
