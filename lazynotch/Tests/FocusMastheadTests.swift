import XCTest
@testable import lazynotch

@MainActor
final class FocusMastheadTests: XCTestCase {
    private let gb = Locale(identifier: "en_GB")
    private let us = Locale(identifier: "en_US")
    private let utc = TimeZone(identifier: "UTC")!
    private let end = Date(timeIntervalSince1970: 1_700_000_000) // 22:13 UTC

    private func headline(_ phase: FocusPhase, kind: FocusKind = .focus, locale: Locale? = nil) -> String {
        FocusMasthead.headline(phase: phase, selectedKind: kind, focusMinutes: 25, locale: locale ?? gb, timeZone: utc)
    }

    func testIdleHeadlineStatesReadiness() {
        XCTAssertEqual(headline(.idle), "25 minutes, ready")
        XCTAssertEqual(headline(.idle, kind: .rest), "5 minute break, ready")
    }

    func testRunningHeadlineUsesLocaleTimeFormat() {
        let focus = FocusPhase.running(kind: .focus, endsAt: end)
        XCTAssertEqual(headline(focus), "Focusing until 22:13")
        XCTAssertTrue(headline(focus, locale: us).hasPrefix("Focusing until 10:13"))
        XCTAssertEqual(headline(.running(kind: .rest, endsAt: end)), "On a break until 22:13")
    }

    func testPausedHeadlineShowsTimeLeft() {
        XCTAssertEqual(headline(.paused(kind: .focus, remaining: 12 * 60 + 40)), "Paused with 12:40 left")
    }

    func testKickerShowsTodaysTally() {
        XCTAssertEqual(FocusMasthead.kicker(sessionsToday: 0), "No sessions yet today")
        XCTAssertEqual(FocusMasthead.kicker(sessionsToday: 1), "1 focus session today")
        XCTAssertEqual(FocusMasthead.kicker(sessionsToday: 2), "2 focus sessions today")
    }
}
