import SwiftUI
import XCTest
@testable import lazynotch

final class PlannerStoreTests: XCTestCase {
    func testRolledToTomorrowKeepsTime() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 10, minute: 0))!
        let original = DateComponents(year: 2026, month: 12, day: 3, hour: 17, minute: 30)

        let rolled = PlannerStore.rolledToTomorrow(original, now: now, calendar: calendar)

        XCTAssertEqual(rolled.year, 2026)
        XCTAssertEqual(rolled.month, 12)
        XCTAssertEqual(rolled.day, 4)
        XCTAssertEqual(rolled.hour, 17)
        XCTAssertEqual(rolled.minute, 30)
    }

    func testRolledToTomorrowKeepsDateOnly() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 10, minute: 0))!
        let original = DateComponents(year: 2026, month: 12, day: 3)

        let rolled = PlannerStore.rolledToTomorrow(original, now: now, calendar: calendar)

        XCTAssertEqual(rolled.year, 2026)
        XCTAssertEqual(rolled.month, 12)
        XCTAssertEqual(rolled.day, 4)
        XCTAssertNil(rolled.hour)
        XCTAssertNil(rolled.minute)
    }

    func testRolledToTomorrowMovesOverdueFromLastWeekToTomorrow() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 21, minute: 0))!
        let lastWeek = DateComponents(year: 2026, month: 11, day: 25, hour: 9, minute: 15)

        let rolled = PlannerStore.rolledToTomorrow(lastWeek, now: now, calendar: calendar)

        XCTAssertEqual(rolled.year, 2026)
        XCTAssertEqual(rolled.month, 12)
        XCTAssertEqual(rolled.day, 4)
        XCTAssertEqual(rolled.hour, 9)
        XCTAssertEqual(rolled.minute, 15)
    }

    func testJoinURLPrecedence() {
        let urlField = URL(string: "https://zoom.us/j/111")!
        let location = "https://meet.google.com/abc-defg-hij"
        let notes = "Join at https://teams.microsoft.com/l/meetup-join/123"

        XCTAssertEqual(
            PlannerStore.joinURL(url: urlField, location: location, notes: notes),
            urlField
        )
        XCTAssertEqual(
            PlannerStore.joinURL(url: nil, location: location, notes: notes)?.absoluteString,
            location
        )
        XCTAssertEqual(
            PlannerStore.joinURL(url: nil, location: "Room 4B", notes: notes)?.absoluteString,
            "https://teams.microsoft.com/l/meetup-join/123"
        )
    }

    func testJoinURLHostAllowList() {
        let allowed = [
            "https://zoom.us/j/123",
            "https://us02web.zoom.us/j/123",
            "https://meet.google.com/abc-defg-hij",
            "https://teams.microsoft.com/l/meetup-join/123",
            "https://teams.live.com/meet/123",
            "https://acme.webex.com/meet/room",
            "https://whereby.com/room",
            "https://around.co/r/room",
        ]
        for raw in allowed {
            let url = URL(string: raw)!
            XCTAssertEqual(PlannerStore.joinURL(url: url, location: nil, notes: nil), url, "Expected \(raw) to be allowed")
        }

        let rejected = [
            "http://zoom.us/j/1",
            "https://notzoom.us/j/1",
            "https://zoom.us.evil.com/j/1",
            "https://example.com/meeting",
        ]
        for raw in rejected {
            let url = URL(string: raw)!
            XCTAssertNil(PlannerStore.joinURL(url: url, location: nil, notes: raw), "Expected \(raw) to be rejected")
        }
    }

    func testMergingDuplicatesAdoptsJoinURLFromDroppedCopy() {
        let start = Date(timeIntervalSinceReferenceDate: 0)
        let end = start.addingTimeInterval(1800)
        let join = URL(string: "https://meet.google.com/abc-defg-hij")!
        let first = PlannerEvent(
            id: "a",
            calendarItemIdentifier: "a",
            title: "Standup",
            start: start,
            end: end,
            isAllDay: false,
            color: .blue,
            joinURL: nil
        )
        let second = PlannerEvent(
            id: "b",
            calendarItemIdentifier: "b",
            title: "Standup",
            start: start,
            end: end,
            isAllDay: false,
            color: .green,
            joinURL: join
        )

        let merged = PlannerStore.mergingDuplicates([first, second])

        XCTAssertEqual(merged.count, 1)
        XCTAssertEqual(merged.first?.color, .blue)
        XCTAssertEqual(merged.first?.joinURL, join)
    }

    func testRollResultSeparatesNothingToMoveFromAFailedSave() {
        struct SaveError: Error {}
        XCTAssertEqual(PlannerStore.rollResult { 3 }, .moved(3))
        XCTAssertEqual(PlannerStore.rollResult { 0 }, .nothingToMove)
        XCTAssertEqual(PlannerStore.rollResult { throw SaveError() }, .failed)
    }

    func testFailedToggleRestoresTheTaskAndReportsFailure() {
        let open = PlannerTask(id: "a", title: "Call Sam", due: nil, dueHasTime: false, isCompleted: false)
        var tasks = [PlannerTask(id: "a", title: "Call Sam", due: nil, dueHasTime: false, isCompleted: true)]
        var completed = ["a": tasks[0]]

        let saved = PlannerStore.settleToggle(saved: false, id: "a", completing: true, tasks: &tasks, completedTasks: &completed)

        XCTAssertFalse(saved)
        XCTAssertEqual(tasks, [open])
        XCTAssertNil(completed["a"])
    }

    func testSavedToggleLeavesTheTaskCompleted() {
        var tasks = [PlannerTask(id: "a", title: "Call Sam", due: nil, dueHasTime: false, isCompleted: true)]
        var completed = ["a": tasks[0]]

        let saved = PlannerStore.settleToggle(saved: true, id: "a", completing: true, tasks: &tasks, completedTasks: &completed)

        XCTAssertTrue(saved)
        XCTAssertTrue(tasks[0].isCompleted)
        XCTAssertNotNil(completed["a"])
    }

    func testRollCandidatesSkipRecurringCompletedAndUndatedTasks() {
        let due = Date(timeIntervalSince1970: 1_000_000)
        func task(_ id: String, due: Date?, done: Bool = false, repeats: Bool = false) -> PlannerTask {
            PlannerTask(id: id, title: id, due: due, dueHasTime: true, isCompleted: done, isRecurring: repeats)
        }
        let tasks = [
            task("open", due: due),
            task("repeats", due: due, repeats: true),
            task("done", due: due, done: true),
            task("undated", due: nil),
        ]
        XCTAssertEqual(PlannerStore.rollCandidates(tasks).map(\.id), ["open"])
        XCTAssertTrue(PlannerStore.rollCandidates([task("repeats", due: due, repeats: true)]).isEmpty)
    }

    func testRepeatingRemindersThatStayAreDetected() {
        let due = Date(timeIntervalSince1970: 1_000_000)
        func task(_ id: String, repeats: Bool, done: Bool = false) -> PlannerTask {
            PlannerTask(id: id, title: id, due: due, dueHasTime: true, isCompleted: done, isRecurring: repeats)
        }
        XCTAssertTrue(PlannerStore.hasRepeatingToStay([task("a", repeats: false), task("b", repeats: true)]))
        XCTAssertFalse(PlannerStore.hasRepeatingToStay([task("a", repeats: false), task("b", repeats: true, done: true)]))
    }
}
