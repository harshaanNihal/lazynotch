import XCTest
@testable import notchi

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

    func testNextBlockedCyclesThroughWaitingSessions() {
        XCTAssertNil(GlobalShortcutService.nextBlockedId(blocked: [], current: nil))
        XCTAssertEqual(GlobalShortcutService.nextBlockedId(blocked: ["a", "b"], current: nil), "a")
        XCTAssertEqual(GlobalShortcutService.nextBlockedId(blocked: ["a", "b"], current: "a"), "b")
        XCTAssertEqual(GlobalShortcutService.nextBlockedId(blocked: ["a", "b"], current: "b"), "a")
        XCTAssertEqual(GlobalShortcutService.nextBlockedId(blocked: ["a", "b"], current: "z"), "a")
    }
}
