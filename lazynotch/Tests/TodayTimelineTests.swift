import Foundation
import XCTest
@testable import lazynotch

final class TodayTimelineTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func date(hour: Int, minute: Int = 0, day: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    private func event(
        _ id: String,
        _ title: String,
        start: Date,
        end: Date,
        isAllDay: Bool = false
    ) -> PlannerEvent {
        PlannerEvent(
            id: id,
            calendarItemIdentifier: id,
            title: title,
            start: start,
            end: end,
            isAllDay: isAllDay,
            color: nil
        )
    }

    private func task(
        _ id: String,
        _ title: String,
        due: Date?,
        dueHasTime: Bool = true,
        isCompleted: Bool = false
    ) -> PlannerTask {
        PlannerTask(
            id: id,
            title: title,
            due: due,
            dueHasTime: dueHasTime,
            isCompleted: isCompleted
        )
    }

    func testAllDayAndImplicitMidnightEventsAreExcludedFromTimedItemsAndHeadline() {
        let now = date(hour: 14)
        let explicitAllDay = event("a1", "Holiday", start: date(hour: 0), end: date(hour: 0, day: 11), isAllDay: true)
        let midnightMarker = event("a2", "GAIL: Earned Media Talk", start: date(hour: 0), end: date(hour: 0), isAllDay: false)
        let fullDaySpan = event("a3", "Offsite", start: date(hour: 0), end: date(hour: 23, minute: 59), isAllDay: false)

        let timeline = TodayTimeline.build(
            events: [explicitAllDay, midnightMarker, fullDaySpan],
            tasks: [],
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(timeline.allDayEvents.map(\.id), ["a1", "a2", "a3"])
        XCTAssertTrue(timeline.timedItems.isEmpty)
        XCTAssertEqual(DayHeadline.resolve(events: [explicitAllDay, midnightMarker, fullDaySpan], now: now, calendar: calendar), .clear)
    }

    func testTimedEventsAndRemindersInterleaveChronologicallyAroundNow() {
        let now = date(hour: 12, minute: 0)
        let standup = event("e1", "Standup", start: date(hour: 10, minute: 30), end: date(hour: 11, minute: 15))
        let lunch = event("e2", "Lunch", start: date(hour: 11, minute: 45), end: date(hour: 12, minute: 30))
        let review = event("e3", "Design review", start: date(hour: 13, minute: 0), end: date(hour: 14, minute: 0))
        let morningReminder = task("r1", "Send notes", due: date(hour: 11, minute: 0))
        let afternoonReminder = task("r2", "Renew domain", due: date(hour: 12, minute: 45))
        let anytimeDateOnly = task("r3", "Book dentist", due: date(hour: 0), dueHasTime: false)
        let anytimeUndated = task("r4", "Water plants", due: nil, dueHasTime: false)

        let timeline = TodayTimeline.build(
            events: [review, standup, lunch],
            tasks: [afternoonReminder, anytimeDateOnly, morningReminder, anytimeUndated],
            now: now,
            calendar: calendar
        )

        XCTAssertEqual(timeline.timedBeforeNow.map(\.id), ["event-e1", "reminder-r1", "event-e2"])
        XCTAssertEqual(timeline.timedBeforeNow.map(\.isPast), [true, true, false])
        XCTAssertEqual(timeline.timedAfterNow.map(\.id), ["reminder-r2", "event-e3"])
        XCTAssertEqual(timeline.timedAfterNow.map(\.isPast), [false, false])
        XCTAssertEqual(timeline.anytimeTasks.map(\.id), ["r3", "r4"])
    }

    func testTiesPlaceEventsBeforeRemindersAndUpcomingHeadlineUsesMinutes() {
        let now = date(hour: 10, minute: 0)
        let standup = event("e1", "Standup", start: date(hour: 10, minute: 15), end: date(hour: 10, minute: 45))
        let reminder = task("r1", "Prep", due: date(hour: 10, minute: 15))

        let timeline = TodayTimeline.build(events: [standup], tasks: [reminder], now: now, calendar: calendar)

        XCTAssertEqual(timeline.timedAfterNow.map(\.id), ["event-e1", "reminder-r1"])
        XCTAssertEqual(DayHeadline.resolve(events: [standup], now: now, calendar: calendar), .upNext(title: "Standup", minutes: 15))
    }
}
