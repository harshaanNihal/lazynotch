import os
import XCTest
@testable import lazynotch

@MainActor
final class CodexUsageBackoffTests: XCTestCase {
    private final class Box: @unchecked Sendable {
        var now = Date(timeIntervalSince1970: 1_000_000)
        var calls = 0
        var result: CodexUsageFetchResult = .failed
    }

    private func service(_ box: Box) -> CodexUsageService {
        CodexUsageService(dependencies: CodexUsageServiceDependencies(
            loadAuth: { .authenticated(CodexAPIAuth(accessToken: "t", accountId: "a")) },
            fetchAPIUsage: { _ in nil },
            fetchAPIResult: { _ in box.calls += 1; return box.result },
            now: { box.now }))
    }

    // usage 7
    func testRateLimitedPollWaitsForRetryAfterInsteadOfPollingEveryMinute() async {
        let box = Box()
        box.result = .rateLimited(retryAfter: 600)
        let s = service(box)
        await s.refreshFromAPI()
        box.now.addTimeInterval(120)
        await s.refreshFromAPI()
        XCTAssertEqual(box.calls, 1, "Retry-After must be honoured")
        box.now.addTimeInterval(600)
        await s.refreshFromAPI()
        XCTAssertEqual(box.calls, 2)
    }

    func testRepeatedFailuresBackOffExponentiallyAndSuccessResets() async {
        let box = Box()
        let s = service(box)
        await s.refreshFromAPI()            // fails, wait 60
        box.now.addTimeInterval(61)
        await s.refreshFromAPI()            // fails, wait 120
        box.now.addTimeInterval(61)
        await s.refreshFromAPI()
        XCTAssertEqual(box.calls, 2, "second failure waits longer than one poll interval")
        box.now.addTimeInterval(61)
        box.result = .success(CodexAPIUsage(hasUnlimitedCredits: true))
        await s.refreshFromAPI()
        XCTAssertEqual(box.calls, 3)
        box.now.addTimeInterval(61)
        await s.refreshFromAPI()
        XCTAssertEqual(box.calls, 4, "success clears the backoff")
    }

    func testRejectedTokenAsksForSignInAndSuccessClearsIt() async {
        let box = Box()
        box.result = .unauthorized
        let s = service(box)
        await s.refreshFromAPI()
        XCTAssertTrue(s.needsSignIn)
        box.now.addTimeInterval(61)
        box.result = .success(CodexAPIUsage(hasUnlimitedCredits: true))
        await s.refreshFromAPI()
        XCTAssertFalse(s.needsSignIn)
    }

    func testHTTPStatusesMapToFetchResults() {
        XCTAssertTrue({ if case .unauthorized = CodexUsageAPIClient.result(statusCode: 401, retryAfterHeader: nil, body: Data()) { true } else { false } }())
        XCTAssertTrue({ if case .rateLimited(let r) = CodexUsageAPIClient.result(statusCode: 429, retryAfterHeader: "120", body: Data()), r == 120 { true } else { false } }())
        XCTAssertTrue({ if case .failed = CodexUsageAPIClient.result(statusCode: 503, retryAfterHeader: nil, body: Data()) { true } else { false } }())
    }
}
