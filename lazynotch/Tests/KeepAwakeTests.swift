import XCTest
@testable import lazynotch

final class KeepAwakeTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    func testDecisionTableIncludingTwoMinuteTail() {
        XCTAssertFalse(KeepAwake.shouldHold(enabled: false, anyWorking: true, lastWorkingAt: now, now: now))
        XCTAssertFalse(KeepAwake.shouldHold(enabled: false, anyWorking: false, lastWorkingAt: now.addingTimeInterval(-30), now: now))

        XCTAssertTrue(KeepAwake.shouldHold(enabled: true, anyWorking: true, lastWorkingAt: nil, now: now))
        XCTAssertFalse(KeepAwake.shouldHold(enabled: true, anyWorking: false, lastWorkingAt: nil, now: now))

        XCTAssertTrue(KeepAwake.shouldHold(enabled: true, anyWorking: false, lastWorkingAt: now, now: now))
        XCTAssertTrue(KeepAwake.shouldHold(enabled: true, anyWorking: false, lastWorkingAt: now.addingTimeInterval(-119), now: now))
        XCTAssertFalse(KeepAwake.shouldHold(enabled: true, anyWorking: false, lastWorkingAt: now.addingTimeInterval(-120), now: now))
        XCTAssertFalse(KeepAwake.shouldHold(enabled: true, anyWorking: false, lastWorkingAt: now.addingTimeInterval(-300), now: now))
    }

    @MainActor
    func testSessionWorkingFiltersWaitingAndStaleSessions() {
        XCTAssertTrue(KeepAwake.isSessionWorking(isProcessing: true, task: .idle, lastActivity: now.addingTimeInterval(-10), now: now))
        XCTAssertTrue(KeepAwake.isSessionWorking(isProcessing: false, task: .working, lastActivity: now.addingTimeInterval(-10), now: now))
        XCTAssertFalse(KeepAwake.isSessionWorking(isProcessing: true, task: .waiting, lastActivity: now.addingTimeInterval(-10), now: now))
        XCTAssertFalse(KeepAwake.isSessionWorking(isProcessing: false, task: .idle, lastActivity: now.addingTimeInterval(-10), now: now))
        XCTAssertFalse(KeepAwake.isSessionWorking(isProcessing: true, task: .working, lastActivity: now.addingTimeInterval(-KeepAwake.staleAfter), now: now))
        // A monitored process keeps a silent long-running session awake; it can't wait forever.
        XCTAssertTrue(KeepAwake.isSessionWorking(isProcessing: true, task: .working, lastActivity: now.addingTimeInterval(-3 * KeepAwake.staleAfter), hasMonitoredProcess: true, now: now))
        XCTAssertFalse(KeepAwake.isSessionWorking(isProcessing: true, task: .waiting, lastActivity: now, hasMonitoredProcess: true, now: now))
    }
}
