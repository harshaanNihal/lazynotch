import AppKit
import XCTest
@testable import lazynotch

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

    func testSessionHistoryRecordsOnCompletionAndPersistsPerDay() async throws {
        var clock = makeDate(hour: 10, minute: 0)
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })

        timer.start(.focus, duration: 0.05)
        clock = clock.addingTimeInterval(1500)
        try await Task.sleep(for: .milliseconds(120))

        XCTAssertEqual(timer.completedFocusSessionsToday, 1)
        XCTAssertEqual(timer.sessionsToday.count, 1)
        XCTAssertEqual(timer.sessionsToday.first?.kind, .focus)

        timer.start(.rest, duration: 0.05)
        clock = clock.addingTimeInterval(300)
        try await Task.sleep(for: .milliseconds(120))

        XCTAssertEqual(timer.completedFocusSessionsToday, 1)
        XCTAssertEqual(timer.sessionsToday.count, 2)
        XCTAssertEqual(timer.sessionsToday.last?.kind, .rest)

        let reloaded = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })
        XCTAssertEqual(reloaded.completedFocusSessionsToday, 1)
        XCTAssertEqual(reloaded.sessionsToday, timer.sessionsToday)
    }

    func testRunningSessionRestoresAfterRelaunch() {
        var clock = makeDate(hour: 10, minute: 0)
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })
        timer.start(.focus)
        let endsAt = clock.addingTimeInterval(25 * 60)

        clock = clock.addingTimeInterval(60)
        let relaunched = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })

        XCTAssertEqual(relaunched.phase, .running(kind: .focus, endsAt: endsAt))
        XCTAssertEqual(relaunched.currentKind, .focus)
    }

    func testFocusSessionThatEndedWhileQuitIsRecordedAsCompleted() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        var clock = start
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })
        timer.start(.focus)
        clock = start.addingTimeInterval(25 * 60 + 600)

        let relaunched = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })

        XCTAssertEqual(relaunched.phase, .idle)
        XCTAssertEqual(relaunched.selectedKind, .rest)
        XCTAssertEqual(relaunched.sessionsToday.count, 1)
        XCTAssertEqual(relaunched.sessionsToday.first?.kind, .focus)
        XCTAssertEqual(relaunched.sessionsToday.first?.duration, 25 * 60)
        XCTAssertEqual(relaunched.completedFocusSessionsToday, 1)
        let again = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })
        XCTAssertEqual(again.sessionsToday.count, 1, "the recovered session is recorded once")
    }

    func testPausedSessionRestoresAfterRelaunch() {
        var clock = makeDate(hour: 10, minute: 0)
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })
        timer.start(.focus)
        clock = clock.addingTimeInterval(300)
        timer.pause()

        clock = clock.addingTimeInterval(3600)
        let relaunched = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })

        XCTAssertEqual(relaunched.phase, .paused(kind: .focus, remaining: 1200))
    }

    func testSessionThatEndedWhileClosedIsNotRestored() {
        var clock = makeDate(hour: 10, minute: 0)
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })
        timer.start(.focus)

        clock = clock.addingTimeInterval(26 * 60)
        let relaunched = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })

        XCTAssertEqual(relaunched.phase, .idle)
    }

    func testDayKeysOlderThanNinetyDaysArePrunedOnLaunch() throws {
        let now = makeDate(hour: 10, minute: 0)
        let calendar = Calendar.current
        let old = try XCTUnwrap(calendar.date(byAdding: .day, value: -91, to: now))
        let recent = try XCTUnwrap(calendar.date(byAdding: .day, value: -89, to: now))
        let countPrefix = "plannerFocusSessions-"
        let historyPrefix = "plannerFocusSessionHistory-"
        let oldCount = countPrefix + String(FocusTimer.historyKey(for: old).dropFirst(historyPrefix.count))
        let recentCount = countPrefix + String(FocusTimer.historyKey(for: recent).dropFirst(historyPrefix.count))
        for key in [FocusTimer.historyKey(for: old), oldCount, FocusTimer.historyKey(for: recent), recentCount] {
            defaults.set(1, forKey: key)
        }

        _ = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { now })

        XCTAssertNil(defaults.object(forKey: FocusTimer.historyKey(for: old)))
        XCTAssertNil(defaults.object(forKey: oldCount))
        XCTAssertNotNil(defaults.object(forKey: FocusTimer.historyKey(for: recent)))
        XCTAssertNotNil(defaults.object(forKey: recentCount))
    }

    func testPauseRecordsOnlyWhenAtLeastOneMinuteRan() {
        var clock = makeDate(hour: 11, minute: 0)
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })

        timer.start(.focus)
        clock = clock.addingTimeInterval(59)
        timer.pause()
        XCTAssertTrue(timer.sessionsToday.isEmpty)
        XCTAssertNotNil(timer.liveSegment(at: clock))

        timer.resume()
        clock = clock.addingTimeInterval(60)
        timer.pause()
        XCTAssertEqual(timer.sessionsToday.count, 1)
        XCTAssertEqual(timer.sessionsToday[0].duration, 60, accuracy: 0.1)
        XCTAssertNil(timer.liveSegment(at: clock))
    }

    func testResetRecordsWhenAtLeastOneMinuteRanAndUndoRevertsIt() {
        var clock = makeDate(hour: 13, minute: 0)
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })

        timer.start(.focus)
        clock = clock.addingTimeInterval(45)
        timer.reset()
        XCTAssertTrue(timer.sessionsToday.isEmpty)

        timer.start(.focus)
        clock = clock.addingTimeInterval(90)
        timer.reset()
        XCTAssertEqual(timer.sessionsToday.count, 1)
        XCTAssertEqual(timer.sessionsToday[0].duration, 90, accuracy: 0.1)

        timer.undoReset()
        XCTAssertTrue(timer.sessionsToday.isEmpty)
        if case .running(.focus, _) = timer.phase {
            // restored
        } else {
            XCTFail("Expected undoReset to restore running phase")
        }
    }

    func testSessionHistoryRollsOverAtMidnight() async throws {
        var clock = makeDate(hour: 23, minute: 50)
        let timer = FocusTimer(defaults: defaults, workspaceNotificationCenter: workspaceCenter, now: { clock })
        timer.start(.focus, duration: 0.05)
        try await Task.sleep(for: .milliseconds(120))
        XCTAssertEqual(timer.sessionsToday.count, 1)
        XCTAssertEqual(timer.completedFocusSessionsToday, 1)

        clock = Calendar.current.date(byAdding: .day, value: 1, to: clock)!
        timer.refreshCompletedCount()
        XCTAssertTrue(timer.sessionsToday.isEmpty)
        XCTAssertEqual(timer.completedFocusSessionsToday, 0)
    }

    func testFocusRiverLayoutDefaultAndWidenedWindows() {
        let now = makeDate(hour: 14, minute: 0)
        let normal = FocusRiverLayout.make(
            sessions: [
                FocusSessionRecord(start: makeDate(hour: 9, minute: 30), end: makeDate(hour: 9, minute: 55), kind: .focus),
                FocusSessionRecord(start: makeDate(hour: 9, minute: 55), end: makeDate(hour: 10, minute: 0), kind: .rest),
            ],
            live: (start: makeDate(hour: 13, minute: 45), end: now, kind: .focus, isRunning: true),
            held: [HeldFinish(sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "s1"), name: "app", finishedAt: makeDate(hour: 13, minute: 52))],
            now: now
        )
        // Whole hours on even boundaries across 09:00-18:00, each placed by its hour.
        XCTAssertEqual(normal.axisLabels.map(\.fraction), [1, 3, 5, 7, 9].map { Double($0) / 9 })
        XCTAssertEqual(normal.focusCount, 1)
        XCTAssertEqual(normal.breakCount, 1)
        XCTAssertEqual(normal.waitingCount, 1)
        XCTAssertEqual(normal.heldMarkers.count, 1)
        XCTAssertNotNil(normal.liveSegment)

        let widened = FocusRiverLayout.make(
            sessions: [
                FocusSessionRecord(start: makeDate(hour: 7, minute: 20), end: makeDate(hour: 7, minute: 45), kind: .focus),
                FocusSessionRecord(start: makeDate(hour: 19, minute: 10), end: makeDate(hour: 19, minute: 35), kind: .focus),
            ],
            live: nil,
            held: [],
            now: now
        )
        // 07:00-20:00 is 13 hours, so every third hour: 09, 12, 15, 18.
        XCTAssertEqual(widened.axisLabels.map(\.fraction), [2, 5, 8, 11].map { Double($0) / 13 })
    }

    func testMotionDampingReturnsNilForStillOrReduceMotion() {
        XCTAssertNil(Motion.damping(.still, reduceMotion: false))
        XCTAssertNil(Motion.damping(.lively, reduceMotion: true))
        XCTAssertNotNil(Motion.damping(.lively, reduceMotion: false))
        XCTAssertNotNil(Motion.damping(.calm, reduceMotion: false))
    }

    func testBreakLegendTextInflects() {
        XCTAssertEqual(PlannerFocusView.breakLegendText(0), "0 breaks")
        XCTAssertEqual(PlannerFocusView.breakLegendText(1), "1 break")
        XCTAssertEqual(PlannerFocusView.breakLegendText(2), "2 breaks")
    }

    private func makeDate(hour: Int, minute: Int) -> Date {
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        return cal.date(bySettingHour: hour, minute: minute, second: 0, of: start) ?? start
    }
}
