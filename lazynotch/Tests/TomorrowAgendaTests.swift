import Foundation
import XCTest
@testable import lazynotch

final class TomorrowAgendaTests: XCTestCase {
    private func calendar(_ zone: String) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: zone)!
        return cal
    }

    private func date(_ cal: Calendar, _ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int = 0) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func event(_ title: String, _ start: Date, minutes: Int = 30, allDay: Bool = false) -> PlannerEvent {
        PlannerEvent(
            id: title, calendarItemIdentifier: title, title: title,
            start: start, end: start.addingTimeInterval(TimeInterval(minutes * 60)), isAllDay: allDay, color: nil
        )
    }

    func testMidnightCallSeenAt2320CountsDown() {
        let cal = calendar("America/Los_Angeles")
        let now = date(cal, 2026, 12, 10, 23, 20)
        let call = event("Call", date(cal, 2026, 12, 11, 0))
        let parts = TomorrowAgenda.split(events: [call], now: now, calendar: cal)
        XCTAssertEqual(parts.today, [])
        XCTAssertEqual(parts.tomorrow, [call])
        XCTAssertEqual(
            DayHeadline.resolve(events: parts.today, tomorrowEvents: parts.tomorrow, now: now, calendar: cal),
            .upNext(title: "Call", minutes: 40)
        )
    }

    func testTomorrowEventThreeHoursAwayIsNothingMoreToday() {
        let cal = calendar("America/Los_Angeles")
        let now = date(cal, 2026, 12, 10, 21, 0)
        let done = event("Done", date(cal, 2026, 12, 10, 9))
        let call = event("Call", date(cal, 2026, 12, 11, 0))
        let parts = TomorrowAgenda.split(events: [done, call], now: now, calendar: cal)
        XCTAssertEqual(DayHeadline.resolve(events: parts.today, tomorrowEvents: parts.tomorrow, now: now, calendar: cal), .finished)
        XCTAssertEqual(TomorrowAgenda.build(events: parts.tomorrow, now: now, calendar: cal).timed, [call])
    }

    func testTodaysNextEventBeatsTomorrow() {
        let cal = calendar("UTC")
        let now = date(cal, 2026, 12, 10, 23, 0)
        let late = event("Late", date(cal, 2026, 12, 10, 23, 30))
        let call = event("Call", date(cal, 2026, 12, 11, 0))
        XCTAssertEqual(
            DayHeadline.resolve(events: [late], tomorrowEvents: [call], now: now, calendar: cal),
            .upNext(title: "Late", minutes: 30)
        )
    }

    func testAllDayTomorrowGoesOnOneLineAndNeverDrivesHeadline() {
        let cal = calendar("UTC")
        let now = date(cal, 2026, 12, 10, 23, 50)
        let holiday = event("Holiday", date(cal, 2026, 12, 11, 0), minutes: 1440, allDay: true)
        let standup = event("Standup", date(cal, 2026, 12, 11, 9, 30))
        let call = event("Call", date(cal, 2026, 12, 11, 0))
        let agenda = TomorrowAgenda.build(events: [standup, holiday, call], now: now, calendar: cal)
        XCTAssertEqual(agenda.allDay, [holiday])
        XCTAssertEqual(agenda.timed, [call, standup])
        XCTAssertEqual(DayHeadline.resolve(events: [], tomorrowEvents: [holiday], now: now, calendar: cal), .clear)
        XCTAssertTrue(TomorrowAgenda.build(events: [], now: now, calendar: cal).isEmpty)
    }

    func testEventRunningIntoTomorrowStaysToday() {
        let cal = calendar("UTC")
        let now = date(cal, 2026, 12, 10, 12)
        let overnight = event("Overnight", date(cal, 2026, 12, 10, 23), minutes: 120)
        XCTAssertEqual(TomorrowAgenda.split(events: [overnight], now: now, calendar: cal).today, [overnight])
    }

    func testDSTFallBackDayStillGroupsByCalendarDay() {
        let cal = calendar("America/New_York")
        let now = date(cal, 2026, 10, 31, 23, 20)
        let midnight = event("Call", date(cal, 2026, 11, 1, 0))
        let late = event("Late", date(cal, 2026, 11, 1, 23, 30))
        let dayAfter = event("After", date(cal, 2026, 11, 2, 0))
        let agenda = TomorrowAgenda.build(events: [dayAfter, late, midnight], now: now, calendar: cal)
        XCTAssertEqual(agenda.timed, [midnight, late])
        XCTAssertEqual(
            DayHeadline.resolve(events: [], tomorrowEvents: [midnight], now: now, calendar: cal),
            .upNext(title: "Call", minutes: 40)
        )
    }
}
