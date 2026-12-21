import Foundation
import XCTest
@testable import lazynotch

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

    func testNoEventsTodayStaysClearWhenTomorrowStartsLater() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let tomorrowNoon = cal.date(byAdding: .hour, value: 36, to: cal.startOfDay(for: now))!
        let later = PlannerEvent(
            id: "t", calendarItemIdentifier: "t", title: "Tomorrow call",
            start: tomorrowNoon, end: tomorrowNoon.addingTimeInterval(1800), isAllDay: false, color: nil
        )
        XCTAssertEqual(DayHeadline.resolve(events: [], tomorrowEvents: [later], now: now, calendar: cal), .clear)
    }

    func testAllDayAndPastEventsAreIgnored() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let dayStart = cal.startOfDay(for: now)
        let dayEnd = cal.date(byAdding: .day, value: 1, to: dayStart)!
        let explicitAllDay = event("Holiday", start: -3600, length: 86_400, allDay: true)
        let implicitMidnightMarker = PlannerEvent(
            id: "midnight", calendarItemIdentifier: "midnight", title: "GAIL: Earned Media Talk",
            start: dayStart, end: dayStart, isAllDay: false, color: nil
        )
        let implicitFullDaySpan = PlannerEvent(
            id: "span", calendarItemIdentifier: "span", title: "Conference",
            start: dayStart, end: dayEnd, isAllDay: false, color: nil
        )
        XCTAssertEqual(DayHeadline.resolve(events: [explicitAllDay], now: now, calendar: cal), .clear)
        XCTAssertEqual(DayHeadline.resolve(events: [implicitMidnightMarker, implicitFullDaySpan], now: now, calendar: cal), .clear)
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
