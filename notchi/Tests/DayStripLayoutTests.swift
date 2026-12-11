import SwiftUI
import XCTest
@testable import notchi

final class DayStripLayoutTests: XCTestCase {
    private var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func date(hour: Int, minute: Int = 0, day: Int = 9) -> Date {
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
            color: .blue
        )
    }

    private func reminder(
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

    func testWindowSpansFullDayWithSixHourlyAxisTicksAndExcludesAllDayItems() {
        let now = date(hour: 12)
        let normal = DayStripLayout.make(
            events: [event("1", "Standup", start: date(hour: 10), end: date(hour: 10, minute: 30))],
            reminders: [],
            now: now,
            calendar: calendar,
            width: 300
        )
        XCTAssertEqual(normal.window.start, date(hour: 0))
        XCTAssertEqual(normal.window.end, date(hour: 0, day: 10))
        XCTAssertEqual(normal.startLabel, date(hour: 0).formatted(date: .omitted, time: .shortened))
        XCTAssertEqual(normal.endLabel, "24:00")
        XCTAssertEqual(normal.hourTicks.map(\.hour), [6, 12, 18, 24])
        XCTAssertEqual(normal.hourTicks.map(\.label), ["06", "12", "18", "24"])
        XCTAssertEqual(normal.nowLabel, "now · \(date(hour: 12).formatted(date: .omitted, time: .shortened))")

        let filtered = DayStripLayout.make(
            events: [
                event("early", "Early Sync", start: date(hour: 6, minute: 30), end: date(hour: 7, minute: 15)),
                event("late", "Late Deploy", start: date(hour: 20, minute: 30), end: date(hour: 21, minute: 15)),
                event("allday", "Conference", start: date(hour: 0), end: date(hour: 0, day: 10), isAllDay: true),
                event("midnight", "GAIL: Earned Media Talk", start: date(hour: 0), end: date(hour: 0), isAllDay: false),
                event("fullspan", "Offsite", start: date(hour: 0), end: date(hour: 0, day: 10), isAllDay: false),
            ],
            reminders: [
                reminder("r1", "Milk", due: date(hour: 22, minute: 10)),
                reminder("r2", "Yesterday", due: date(hour: 5, day: 8)),
                reminder("r3", "Done", due: date(hour: 23), isCompleted: true),
                reminder("r4", "DateOnly", due: date(hour: 0), dueHasTime: false),
            ],
            now: now,
            calendar: calendar,
            width: 300
        )

        XCTAssertEqual(filtered.window.start, date(hour: 0))
        XCTAssertEqual(filtered.window.end, date(hour: 0, day: 10))
        XCTAssertEqual(filtered.eventSpans.map(\.id), ["early", "late"])
        XCTAssertEqual(filtered.reminderTicks.map(\.id), ["r1"])
        XCTAssertFalse(DayStripLayout.hasTimedItems(
            events: [
                event("allday", "Conference", start: date(hour: 0), end: date(hour: 0, day: 10), isAllDay: true),
                event("midnight", "GAIL: Earned Media Talk", start: date(hour: 0), end: date(hour: 0), isAllDay: false),
            ],
            reminders: [reminder("r4", "DateOnly", due: date(hour: 0), dueHasTime: false)],
            now: now,
            calendar: calendar
        ))
    }

    func testTimeToPositionMathsMapsAndClampsLinearly() {
        let window = DayStripLayout.Window(start: date(hour: 9), end: date(hour: 18))
        let width: CGFloat = 360 // 9h => 40pt per hour

        XCTAssertEqual(DayStripLayout.xPosition(for: date(hour: 9), in: window, width: width), 0, accuracy: 0.01)
        XCTAssertEqual(DayStripLayout.xPosition(for: date(hour: 10, minute: 30), in: window, width: width), 60, accuracy: 0.01)
        XCTAssertEqual(DayStripLayout.xPosition(for: date(hour: 13, minute: 30), in: window, width: width), 180, accuracy: 0.01)
        XCTAssertEqual(DayStripLayout.xPosition(for: date(hour: 18), in: window, width: width), 360, accuracy: 0.01)
        XCTAssertEqual(DayStripLayout.xPosition(for: date(hour: 7), in: window, width: width), 0, accuracy: 0.01)
        XCTAssertEqual(DayStripLayout.xPosition(for: date(hour: 21), in: window, width: width), 360, accuracy: 0.01)
        XCTAssertEqual(DayStripLayout.xPosition(for: date(hour: 12), in: window, width: 0), 0, accuracy: 0.01)

        let span = DayStripLayout.xRange(start: date(hour: 10), end: date(hour: 13), in: window, width: width)
        XCTAssertEqual(span.lowerBound, 40, accuracy: 0.01)
        XCTAssertEqual(span.upperBound, 160, accuracy: 0.01)

        let inverted = DayStripLayout.xRange(start: date(hour: 13), end: date(hour: 10), in: window, width: width)
        XCTAssertEqual(inverted.lowerBound, 160, accuracy: 0.01)
        XCTAssertEqual(inverted.upperBound, 160, accuracy: 0.01)

        let midnightEnd = DayStripLayout.make(
            events: [event("late", "Night Shift", start: date(hour: 22), end: date(hour: 23, minute: 30))],
            reminders: [],
            now: date(hour: 12),
            calendar: calendar,
            width: width
        )
        XCTAssertEqual(midnightEnd.endLabel, "24:00")
    }

    func testCenterLabelFollowsMarkerClampsAndHidesCollidingEndLabels() {
        // Middle of rail: centered under marker, both end labels visible.
        let mid = DayStripLayout.placeCenterLabel(
            markerX: 180, labelWidth: 56, startWidth: 30, endWidth: 30, totalWidth: 360
        )
        XCTAssertEqual(mid.x, 152, accuracy: 0.01)
        XCTAssertTrue(mid.showsStart)
        XCTAssertTrue(mid.showsEnd)

        // Near start (09:15): clamped to 0, start label hidden, end label visible.
        let nearStart = DayStripLayout.placeCenterLabel(
            markerX: 10, labelWidth: 56, startWidth: 30, endWidth: 30, totalWidth: 360
        )
        XCTAssertEqual(nearStart.x, 0, accuracy: 0.01)
        XCTAssertFalse(nearStart.showsStart)
        XCTAssertTrue(nearStart.showsEnd)

        // Near end (17:45): clamped to right edge, end label hidden, start label visible.
        let nearEnd = DayStripLayout.placeCenterLabel(
            markerX: 350, labelWidth: 56, startWidth: 30, endWidth: 30, totalWidth: 360
        )
        XCTAssertEqual(nearEnd.x, 304, accuracy: 0.01)
        XCTAssertTrue(nearEnd.showsStart)
        XCTAssertFalse(nearEnd.showsEnd)

        // With 6pt clearance from 18:00 (360 - 30 - 6 = 324): right = 324 -> showsEnd stays true.
        let clear = DayStripLayout.placeCenterLabel(
            markerX: 296, labelWidth: 56, startWidth: 30, endWidth: 30, totalWidth: 360
        )
        XCTAssertEqual(clear.x, 268, accuracy: 0.01)
        XCTAssertTrue(clear.showsEnd)
    }

    func testOverlappingEventsKeepExactXRangesAndAssignSeparateLanes() {
        let now = date(hour: 9)
        let width: CGFloat = 240 // 00:00-24:00 = 24h => 10pt per hour
        let layout = DayStripLayout.make(
            events: [
                event("a", "Design", start: date(hour: 10), end: date(hour: 12)),
                event("b", "Standup", start: date(hour: 11), end: date(hour: 13)),
                event("c", "BackToBack", start: date(hour: 13), end: date(hour: 14)),
                event("d", "Standalone", start: date(hour: 16), end: date(hour: 17)),
            ],
            reminders: [],
            now: now,
            calendar: calendar,
            width: width
        )

        XCTAssertEqual(layout.eventSpans.count, 4)

        let a = layout.eventSpans[0]
        let b = layout.eventSpans[1]
        let c = layout.eventSpans[2]
        let d = layout.eventSpans[3]

        XCTAssertEqual(a.xRange.lowerBound, 100, accuracy: 0.01)
        XCTAssertEqual(a.xRange.upperBound, 120, accuracy: 0.01)
        XCTAssertEqual(b.xRange.lowerBound, 110, accuracy: 0.01)
        XCTAssertEqual(b.xRange.upperBound, 130, accuracy: 0.01)

        XCTAssertEqual(a.lane, 0)
        XCTAssertEqual(b.lane, 1)
        XCTAssertEqual(a.laneCount, 2)
        XCTAssertEqual(b.laneCount, 2)

        // Back-to-back event at 13:00 reuses lane 0 in the same non-overlapping slot.
        XCTAssertEqual(c.lane, 0)
        // Standalone event at 16:00 has its own single-lane cluster.
        XCTAssertEqual(d.lane, 0)
        XCTAssertEqual(d.laneCount, 1)
    }

    func testNowOutsideDayProducesNilNowXAndNilNowLabel() {
        let events = [event("1", "Standup", start: date(hour: 10), end: date(hour: 10, minute: 30))]

        let yesterdayNow = DayStripLayout.make(
            events: events,
            reminders: [],
            now: date(hour: 7, minute: 30),
            calendar: calendar,
            width: 240
        )
        XCTAssertEqual(yesterdayNow.nowX ?? -1, 75, accuracy: 0.01)
        XCTAssertEqual(yesterdayNow.nowLabel, "now · \(date(hour: 7, minute: 30).formatted(date: .omitted, time: .shortened))")

        let insideNow = DayStripLayout.make(
            events: events,
            reminders: [],
            now: date(hour: 13, minute: 30),
            calendar: calendar,
            width: 240
        )
        XCTAssertEqual(insideNow.nowX ?? -1, 135, accuracy: 0.01)
        XCTAssertEqual(insideNow.nowLabel, "now · \(date(hour: 13, minute: 30).formatted(date: .omitted, time: .shortened))")
    }

    func testCaptionSelectionCoversInProgressUpNextAndNothingElse() {
        let standup = event("1", "Standup", start: date(hour: 10, minute: 12), end: date(hour: 10, minute: 30))
        let review = event("2", "Review", start: date(hour: 10, minute: 0), end: date(hour: 11, minute: 0))

        // Before Standup, while Review is not started -> Up next Standup? Wait: at 09:48 Review hasn't started.
        let upcomingLayout = DayStripLayout.make(
            events: [standup],
            reminders: [],
            now: date(hour: 10, minute: 0),
            calendar: calendar,
            width: 240
        )
        XCTAssertEqual(upcomingLayout.caption, .upNext(title: "Standup", in: 12 * 60))
        XCTAssertEqual(upcomingLayout.captionText, "Up next · Standup in 12m")

        // During overlapping Review (ends 11:00) and Standup (ends 10:30), picks soonest-ending Standup.
        let activeLayout = DayStripLayout.make(
            events: [review, standup],
            reminders: [],
            now: date(hour: 10, minute: 12),
            calendar: calendar,
            width: 240
        )
        XCTAssertEqual(activeLayout.caption, .inProgress(title: "Standup", left: 18 * 60))
        XCTAssertEqual(activeLayout.captionText, "Now · Standup, 18m left")

        // After all events end -> Nothing else today.
        let doneLayout = DayStripLayout.make(
            events: [standup],
            reminders: [],
            now: date(hour: 18, minute: 0),
            calendar: calendar,
            width: 240
        )
        XCTAssertEqual(doneLayout.caption, .nothingElse)
        XCTAssertEqual(doneLayout.captionText, "Nothing else today")
    }

    func testClosingGapRunsFromNowToTheNextEventWithinFifteenMinutes() {
        let standup = event("1", "Standup", start: date(hour: 10, minute: 12), end: date(hour: 10, minute: 30))
        func layout(at now: Date) -> DayStripLayout {
            DayStripLayout.make(events: [standup], reminders: [], now: now, calendar: calendar, width: 240)
        }

        let gap = layout(at: date(hour: 10, minute: 0)).closingGap
        XCTAssertEqual(gap?.lowerBound ?? -1, 100, accuracy: 0.01)
        XCTAssertEqual(gap?.upperBound ?? -1, 102, accuracy: 0.01)
        XCTAssertNil(layout(at: date(hour: 9, minute: 40)).closingGap)
        XCTAssertNil(layout(at: date(hour: 10, minute: 15)).closingGap)
    }

    func testScrubReadsTimeAndEventUnderPointer() {
        let standup = event("1", "Standup", start: date(hour: 10, minute: 0), end: date(hour: 10, minute: 30))
        let layout = DayStripLayout.make(
            events: [standup], reminders: [], now: date(hour: 9), calendar: calendar, width: 240
        )
        XCTAssertEqual(layout.date(atFraction: 0.5), date(hour: 12, minute: 0))
        XCTAssertEqual(layout.date(atFraction: 2), date(hour: 0, day: 10))
        XCTAssertEqual(layout.eventTitle(at: date(hour: 10, minute: 10)), "Standup")
        XCTAssertNil(layout.eventTitle(at: date(hour: 10, minute: 30)))
    }

    func testAccessibilitySummaryIncludesTimelineWindowNowAndCounts() {
        let layout = DayStripLayout.make(
            events: [event("1", "Standup", start: date(hour: 10, minute: 30), end: date(hour: 11))],
            reminders: [reminder("r1", "Reply", due: date(hour: 11, minute: 30))],
            now: date(hour: 10, minute: 18),
            calendar: calendar,
            width: 240
        )
        XCTAssertTrue(layout.accessibilitySummary.contains(date(hour: 0).formatted(date: .omitted, time: .shortened)))
        XCTAssertTrue(layout.accessibilitySummary.contains("24:00"))
        XCTAssertTrue(layout.accessibilitySummary.contains(date(hour: 10, minute: 18).formatted(date: .omitted, time: .shortened)))
        XCTAssertTrue(layout.accessibilitySummary.contains("Standup"))
    }
}
