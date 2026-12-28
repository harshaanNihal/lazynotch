import os
import XCTest
@testable import lazynotch

final class ClaudeCLIResolverMissCacheTests: XCTestCase {
    override func setUp() { super.setUp(); ClaudeCLIResolver.resetTestingHooks() }
    override func tearDown() { ClaudeCLIResolver.resetTestingHooks(); super.tearDown() }

    // usage 6
    func testAMissIsNotRetriedUntilTheNegativeCacheLapses() {
        let probes = OSAllocatedUnfairLock(initialState: 0)
        ClaudeCLIResolver.testHooks = .init(
            environment: { ["SHELL": "/mock/zsh"] },
            isExecutableFile: { $0 == "/mock/zsh" },
            runProcess: { _, _, _ in probes.withLock { $0 += 1 }; return nil })
        let start = Date(timeIntervalSince1970: 1_000_000)

        XCTAssertNil(ClaudeCLIResolver.resolveUserAgent(now: start))
        let afterFirst = probes.withLock { $0 }
        XCTAssertGreaterThan(afterFirst, 0)

        XCTAssertNil(ClaudeCLIResolver.resolveUserAgent(now: start.addingTimeInterval(60)))
        XCTAssertEqual(probes.withLock { $0 }, afterFirst, "a recent miss must not spawn shells again")

        XCTAssertNil(ClaudeCLIResolver.resolveUserAgent(now: start.addingTimeInterval(ClaudeCLIResolver.missRetryInterval + 1)))
        XCTAssertGreaterThan(probes.withLock { $0 }, afterFirst)
    }

    /// The app's own lookup may still be running when a test starts; its late answer must not reach that test.
    func testResetWaitsForALookupInFlight() {
        let started = DispatchSemaphore(value: 0)
        ClaudeCLIResolver.testHooks = .init(
            environment: { ["SHELL": "/mock/zsh"] },
            isExecutableFile: { _ in true },
            runProcess: { _, _, _ in started.signal(); Thread.sleep(forTimeInterval: 0.3); return "9.9.9" })
        DispatchQueue.global().async { _ = ClaudeCLIResolver.resolveUserAgent() }
        XCTAssertEqual(started.wait(timeout: .now() + 5), .success)

        ClaudeCLIResolver.resetTestingHooks()
        ClaudeCLIResolver.testHooks = .init(environment: { [:] }, isExecutableFile: { _ in false }, runProcess: { _, _, _ in nil })

        XCTAssertNil(ClaudeCLIResolver.resolveUserAgent())
    }
}
