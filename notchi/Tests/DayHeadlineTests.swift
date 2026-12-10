import Foundation
import XCTest
@testable import notchi

final class DayHeadlineTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func event(_ title: String, start: TimeInterval, length: TimeInterval = 1800, allDay: Bool = false) -> PlannerEvent {
        PlannerEvent(
            id: title, calendarItemIdentifier: title, title: title,
            start: now.addingTimeInterval(start), end: now.addingTimeInterval(start + length),
            isAllDay: allDay, color: nil
        )
    }

    func testEmptyDayIsClear() {
        XCTAssertEqual(DayHeadline.resolve(events: [], now: now), .clear)
    }

    func testAllDayAndPastEventsAreIgnored() {
        let events = [event("Holiday", start: -3600, length: 86_400, allDay: true)]
        XCTAssertEqual(DayHeadline.resolve(events: events, now: now), .clear)
    }

    func testDayWhoseEventsAreOverIsFinishedNotClear() {
        let events = [event("Holiday", start: -3600, length: 86_400, allDay: true), event("Done", start: -7200)]
        XCTAssertEqual(DayHeadline.resolve(events: events, now: now), .finished)
    }

    func testNearestUpcomingEventCountsDownRoundedUp() {
        let events = [event("Later", start: 1500), event("Standup", start: 11 * 60 + 10)]
        XCTAssertEqual(DayHeadline.resolve(events: events, now: now), .upNext(title: "Standup", minutes: 12))
    }

    func testEventInProgressWinsOverTheNext() {
        let events = [event("Next", start: 300), event("Review", start: -600)]
        XCTAssertEqual(DayHeadline.resolve(events: events, now: now), .now(title: "Review"))
    }

    func testFarEventShowsItsClockTime() {
        let events = [event("Planning", start: 3 * 3600)]
        XCTAssertEqual(DayHeadline.resolve(events: events, now: now), .later(title: "Planning", start: now.addingTimeInterval(3 * 3600)))
    }
}
