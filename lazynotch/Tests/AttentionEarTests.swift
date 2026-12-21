import XCTest
@testable import lazynotch

final class AttentionEarTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    func testRunningFocusWinsOverMeetings() {
        let content = AgendaEarContent.resolve(
            focusPhase: .running(kind: .focus, endsAt: now.addingTimeInterval(600)),
            focusRemaining: 600,
            eventStarts: [now.addingTimeInterval(120)],
            now: now
        )
        XCTAssertEqual(content, .focus(remaining: 600))
    }

    func testMeetingWithinFifteenMinutesShowsMinutesAway() {
        let content = AgendaEarContent.resolve(focusPhase: .idle, focusRemaining: 0, eventStarts: [now.addingTimeInterval(11 * 60 + 5)], now: now)
        XCTAssertEqual(content, .meeting(minutesAway: 12))
    }

    func testNothingSoonFallsBack() {
        let later = AgendaEarContent.resolve(focusPhase: .idle, focusRemaining: 0, eventStarts: [now.addingTimeInterval(3600), now.addingTimeInterval(-60)], now: now)
        XCTAssertNil(later)
    }

    func testPausedFocusAndDoneStatesAndPriority() {
        let paused = AgendaEarContent.resolve(
            focusPhase: .paused(kind: .focus, remaining: 420),
            focusRemaining: 420,
            eventStarts: [],
            now: now
        )
        XCTAssertEqual(paused, .focusPaused(remaining: 420))

        let meetingBeatsPaused = AgendaEarContent.resolve(
            focusPhase: .paused(kind: .focus, remaining: 420),
            focusRemaining: 420,
            eventStarts: [now.addingTimeInterval(300)],
            now: now
        )
        XCTAssertEqual(meetingBeatsPaused, .meeting(minutesAway: 5))

        let doneFresh = AgendaEarContent.resolve(
            focusPhase: .idle,
            focusRemaining: 0,
            focusCompletedAt: now.addingTimeInterval(-59),
            eventStarts: [],
            now: now
        )
        XCTAssertEqual(doneFresh, .focusDone)

        let doneExpired = AgendaEarContent.resolve(
            focusPhase: .idle,
            focusRemaining: 0,
            focusCompletedAt: now.addingTimeInterval(-60),
            eventStarts: [],
            now: now
        )
        XCTAssertNil(doneExpired)
    }

    func testNextBlockedCyclesThroughWaitingSessions() {
        XCTAssertNil(GlobalShortcutService.nextBlockedId(blocked: [], current: nil))
        XCTAssertEqual(GlobalShortcutService.nextBlockedId(blocked: ["a", "b"], current: nil), "a")
        XCTAssertEqual(GlobalShortcutService.nextBlockedId(blocked: ["a", "b"], current: "a"), "b")
        XCTAssertEqual(GlobalShortcutService.nextBlockedId(blocked: ["a", "b"], current: "b"), "a")
        XCTAssertEqual(GlobalShortcutService.nextBlockedId(blocked: ["a", "b"], current: "z"), "a")
    }
}
