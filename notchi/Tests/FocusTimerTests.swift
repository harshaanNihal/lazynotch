import AppKit
import XCTest
@testable import notchi

@MainActor
final class FocusTimerTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!
    private var workspaceCenter: NotificationCenter!

    override func setUp() {
        super.setUp()
        suiteName = "FocusTimerTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
        workspaceCenter = NotificationCenter()
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        workspaceCenter = nil
        super.tearDown()
    }

    func testFocusLengthPersistsAndSetsNextRunDuration() {
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter)
        XCTAssertEqual(timer.focusMinutes, 25)
        XCTAssertEqual(timer.currentDuration, 25 * 60)

        timer.focusMinutes = 45
        XCTAssertEqual(defaults.integer(forKey: "focusLengthMinutes"), 45)
        XCTAssertEqual(timer.currentDuration, 45 * 60)
        XCTAssertEqual(timer.remaining(at: Date()), 45 * 60)

        timer.start(.focus)
        XCTAssertEqual(timer.currentDuration, 45 * 60)
        if case .running(let kind, let endsAt) = timer.phase {
            XCTAssertEqual(kind, .focus)
            XCTAssertEqual(endsAt.timeIntervalSinceNow, 45 * 60, accuracy: 2)
        } else {
            XCTFail("Expected running phase")
        }

        let reloaded = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter)
        XCTAssertEqual(reloaded.focusMinutes, 45)
    }

    func testExtendAddsTimeWhenRunningAndPaused() {
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter)
        timer.extend(by: 300)
        XCTAssertEqual(timer.phase, .idle)

        timer.start(.focus)
        let beforeExtend = timer.remaining(at: Date())
        timer.extend(by: 300)
        XCTAssertEqual(timer.currentDuration, 25 * 60 + 300)
        XCTAssertGreaterThan(timer.remaining(at: Date()), beforeExtend + 295)

        timer.pause()
        guard case .paused(_, let pausedRemaining) = timer.phase else {
            return XCTFail("Expected paused phase")
        }
        timer.extend(by: 300)
        XCTAssertEqual(timer.currentDuration, 25 * 60 + 600)
        if case .paused(_, let extendedRemaining) = timer.phase {
            XCTAssertEqual(extendedRemaining, pausedRemaining + 300, accuracy: 0.1)
        } else {
            XCTFail("Expected paused phase after extend")
        }
    }

    func testSleepNotificationPausesRunningTimer() async throws {
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter)
        timer.start(.focus)
        XCTAssertNotEqual(timer.phase, .idle)

        workspaceCenter.post(name: NSWorkspace.willSleepNotification, object: nil)
        try await Task.sleep(for: .milliseconds(50))

        if case .paused(let kind, _) = timer.phase {
            XCTAssertEqual(kind, .focus)
        } else {
            XCTFail("Expected timer to pause on willSleepNotification, got \(timer.phase)")
        }
    }

    func testSpokenRemainingRoundsToWholeMinutesUntilTheLast() {
        XCTAssertEqual(PlannerFocusView.spokenRemaining(1_499), PlannerFocusView.spokenRemaining(1_500))
        XCTAssertNotEqual(PlannerFocusView.spokenRemaining(45), PlannerFocusView.spokenRemaining(44))
        XCTAssertFalse(PlannerFocusView.spokenRemaining(1_500).isEmpty)
    }
}
