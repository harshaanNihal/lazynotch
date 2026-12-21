import XCTest
@testable import lazynotch

/// Codex and Devin report their own errors, and the usage page names a failure and offers the footer's recovery.
@MainActor
final class UsageStatusTests: XCTestCase {
    private final class Box: @unchecked Sendable {
        var now = Date(timeIntervalSince1970: 1_000_000)
        var auth: CodexAuthRead = .authenticated(CodexAPIAuth(accessToken: "t", accountId: "a"))
        var result: CodexUsageFetchResult = .failed
    }

    private func codex(_ box: Box) -> CodexUsageService {
        CodexUsageService(dependencies: CodexUsageServiceDependencies(
            loadAuth: { box.auth },
            fetchAPIUsage: { _ in nil },
            fetchAPIResult: { _ in box.result },
            now: { box.now }))
    }

    private let held = CodexAPIUsage(session: QuotaPeriod(utilization: 40, resetDate: Date(timeIntervalSince1970: 2_000_000)))

    // MARK: Codex

    func testSignedOutCodexNamesItAndOffersReconnect() async {
        let box = Box()
        box.auth = .signedOut
        let service = codex(box)
        await service.refreshFromAPI()
        XCTAssertNotNil(service.error)
        XCTAssertEqual(service.recoveryAction, .reconnect)
    }

    func testRejectedCodexTokenWithNoFiguresIsAnErrorWithReconnect() async {
        let box = Box()
        box.result = .unauthorized
        let service = codex(box)
        await service.refreshFromAPI()
        XCTAssertNotNil(service.error)
        XCTAssertNil(service.statusMessage)
        XCTAssertEqual(service.recoveryAction, .reconnect)
    }

    func testFailedRefreshBesideHeldFiguresIsAStatusNotAnError() async {
        let box = Box()
        box.result = .success(held)
        let service = codex(box)
        await service.refreshFromAPI()
        XCTAssertNil(service.error)
        XCTAssertEqual(service.recoveryAction, .none)

        box.now.addTimeInterval(61)
        box.result = .failed
        await service.refreshFromAPI()
        XCTAssertNil(service.error)
        XCTAssertNotNil(service.statusMessage)
        XCTAssertTrue(service.isUsageStale)
        XCTAssertEqual(service.recoveryAction, .retry)
    }

    func testCodexSuccessClearsFailureAndStampsTheUpdateTime() async {
        let box = Box()
        box.result = .rateLimited(retryAfter: nil)
        let service = codex(box)
        await service.refreshFromAPI()
        XCTAssertNotNil(service.error)
        XCTAssertNil(service.lastUpdated)

        box.now.addTimeInterval(1_000)
        box.result = .success(held)
        await service.refreshFromAPI()
        XCTAssertNil(service.error)
        XCTAssertNil(service.statusMessage)
        XCTAssertEqual(service.recoveryAction, .none)
        XCTAssertEqual(service.lastUpdated, box.now)
    }

    func testFooterStateCarriesTheCodexError() async {
        let box = Box()
        box.result = .failed
        let service = codex(box)
        await service.refreshFromAPI()

        let session = SessionData(sessionId: "codex", provider: .codex, cwd: "/tmp")
        let state = SharedUsageBarState.resolve(
            activeSessions: [session], contextSession: session, period: .session,
            claudeService: ClaudeUsageService.shared, claudeAccountName: nil,
            codexService: service, devinService: DevinUsageService(readUsage: { _ in nil }, hasDatabase: { false }),
            tightestWindow: nil)
        XCTAssertEqual(state?.provider, .codex)
        XCTAssertEqual(state?.error, service.error)
        XCTAssertNotNil(state?.error)
        XCTAssertEqual(state?.recoveryAction, .retry)
    }

    // MARK: Devin

    func testUnreadableDevinDatabaseIsAnError() async {
        let service = DevinUsageService(readUsage: { _ in nil }, hasDatabase: { true })
        await service.refresh()
        await service.refresh()
        XCTAssertNotNil(service.error)
        XCTAssertEqual(service.recoveryAction, .retry)
    }

    func testASingleBusyDevinReadShowsNoErrorButTwoInARowDo() async {
        let service = DevinUsageService(readUsage: { _ in nil }, hasDatabase: { true })
        await service.refresh()
        XCTAssertNil(service.error)
        XCTAssertEqual(service.recoveryAction, .none)
        await service.refresh()
        XCTAssertNotNil(service.error)
    }

    func testDevinThatIsNotInstalledIsNotAnError() async {
        let service = DevinUsageService(readUsage: { _ in nil }, hasDatabase: { false })
        await service.refresh()
        XCTAssertNil(service.error)
        XCTAssertEqual(service.recoveryAction, .none)
    }

    func testDevinClosedAfterReadingExplainsStaleFigures() async {
        let at = Date(timeIntervalSince1970: 1_790_490_000)
        let usage = DevinUsage(daily: QuotaPeriod(utilization: 5, resetDate: at.addingTimeInterval(3600)), weekly: nil)
        let service = DevinUsageService(readUsage: { _ in usage }, now: { at }, hasDatabase: { true }, isDesktopRunning: { false })
        await service.refresh()
        XCTAssertNil(service.error)
        XCTAssertNotNil(service.statusMessage)
        XCTAssertEqual(service.lastUpdated, at)
    }

    // MARK: Status line

    func testStatusLineShowsOnlyWithSomethingToSay() {
        XCTAssertNil(UsageStatusLine.make(error: nil, statusMessage: nil, recovery: .none, updatedAt: nil))
        XCTAssertNotNil(UsageStatusLine.make(error: "Couldn't reach Codex", statusMessage: nil, recovery: .none, updatedAt: nil))
        XCTAssertNotNil(UsageStatusLine.make(error: nil, statusMessage: "Stale data", recovery: .none, updatedAt: nil))
        XCTAssertNotNil(UsageStatusLine.make(error: nil, statusMessage: nil, recovery: .none, updatedAt: Date()))
        XCTAssertNotNil(UsageStatusLine.make(error: nil, statusMessage: nil, recovery: .retry, updatedAt: nil))
    }

    func testStatusLinePrefersTheErrorAndOffersRecoveryOnlyForRetryAndReconnect() throws {
        let line = try XCTUnwrap(UsageStatusLine.make(error: "E", statusMessage: "S", recovery: .reconnect, updatedAt: nil))
        XCTAssertEqual(line.message, "E")
        XCTAssertTrue(line.showsRecovery)
        let wait = try XCTUnwrap(UsageStatusLine.make(error: "E", statusMessage: nil, recovery: .waitForClaudeCode, updatedAt: nil))
        XCTAssertFalse(wait.showsRecovery)
    }

    func testUsagePageStatusLineForAFailingCodexOffersRetry() async throws {
        let box = Box()
        box.result = .success(held)
        let service = codex(box)
        await service.refreshFromAPI()
        XCTAssertNil(UsageDetailView.statusLine(service)?.message, "healthy: just the update time")
        XCTAssertNotNil(UsageDetailView.statusLine(service)?.updatedAt)

        box.now.addTimeInterval(61)
        box.result = .failed
        await service.refreshFromAPI()
        let line = try XCTUnwrap(UsageDetailView.statusLine(service))
        XCTAssertNotNil(line.message)
        XCTAssertTrue(line.showsRecovery)
    }

    func testUpdatedTextIsRelative() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertEqual(UsageStatusLine.relativeAge(now.addingTimeInterval(-20), now: now), "just now")
        XCTAssertTrue(UsageStatusLine.updatedText(now.addingTimeInterval(-14 * 60), now: now).contains("14"))
        XCTAssertTrue(UsageStatusLine.costsUpdatedText(now.addingTimeInterval(-3600), now: now).contains("1"))
    }
}
