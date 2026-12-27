import SwiftUI
import XCTest
@testable import lazynotch

final class IntentTextTests: XCTestCase {
    private let utc = TimeZone(secondsFromGMT: 0)!
    private let enUS = Locale(identifier: "en_US_POSIX")
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    func testWhileQuietShortcutsGetCountsAndNoNames() {
        let events = (1...5).map {
            makeEvent(id: "\($0)", title: "Acme layoffs", start: now.addingTimeInterval(Double($0) * 600), end: now.addingTimeInterval(9000))
        }
        let summary = IntentText.todaySummary(events: events, openTaskCount: 2, now: now, locale: enUS, timeZone: utc, isQuiet: true)
        XCTAssertEqual(summary, "Upcoming events: 5. Open tasks due today or overdue: 2.")
        XCTAssertEqual(IntentText.agentsNeedingYou(titles: ["secret-project", "other"], isQuiet: true), "Agents that need you: 2")
    }

    func testTodaySummaryWithZeroEventsAndZeroTasks() {
        let summary = IntentText.todaySummary(
            events: [],
            openTaskCount: 0,
            now: now,
            locale: enUS,
            timeZone: utc
        )

        XCTAssertEqual(summary, "No upcoming events. No open tasks due today or overdue.")
    }

    func testTodaySummaryWithOneEventAndOneTaskUsesSingularTask() {
        let start = now.addingTimeInterval(3600)
        let events = [
            makeEvent(id: "1", title: "Standup", start: start, end: start.addingTimeInterval(1800))
        ]

        let summary = IntentText.todaySummary(
            events: events,
            openTaskCount: 1,
            now: now,
            locale: enUS,
            timeZone: utc
        )

        let expectedTime = shortTime(start)
        XCTAssertEqual(summary, "Next: \(expectedTime) Standup. 1 open task due today or overdue.")
    }

    func testTodaySummaryLimitsToFirstThreeUpcomingSortedEventsAndPluralTasks() {
        let allDay = makeEvent(
            id: "allday",
            title: "All Day Offsite",
            start: now.addingTimeInterval(-3600),
            end: now.addingTimeInterval(36_000),
            isAllDay: true
        )
        let ended = makeEvent(
            id: "ended",
            title: "Past Meeting",
            start: now.addingTimeInterval(-7200),
            end: now.addingTimeInterval(-60)
        )
        let fourth = makeEvent(
            id: "4",
            title: "Fourth",
            start: now.addingTimeInterval(4 * 3600),
            end: now.addingTimeInterval(5 * 3600)
        )
        let second = makeEvent(
            id: "2",
            title: "Second",
            start: now.addingTimeInterval(2 * 3600),
            end: now.addingTimeInterval(3 * 3600)
        )
        let ongoing = makeEvent(
            id: "1",
            title: "Ongoing",
            start: now.addingTimeInterval(-600),
            end: now.addingTimeInterval(1200)
        )
        let third = makeEvent(
            id: "3",
            title: "Third",
            start: now.addingTimeInterval(3 * 3600),
            end: now.addingTimeInterval(4 * 3600)
        )

        let summary = IntentText.todaySummary(
            events: [fourth, allDay, second, ended, third, ongoing],
            openTaskCount: 4,
            now: now,
            locale: enUS,
            timeZone: utc
        )

        let expected = "Next: \(shortTime(ongoing.start)) Ongoing, \(shortTime(second.start)) Second, \(shortTime(third.start)) Third. 4 open tasks due today or overdue."
        XCTAssertEqual(summary, expected)
        XCTAssertFalse(summary.contains("Fourth"))
        XCTAssertFalse(summary.contains("All Day Offsite"))
        XCTAssertFalse(summary.contains("Past Meeting"))
    }

    func testTodaySummaryFiltersTasksToIncompleteWithDueDate() {
        let tasks = [
            PlannerTask(id: "due-open", title: "Ship D4", due: now.addingTimeInterval(1800), dueHasTime: true, isCompleted: false),
            PlannerTask(id: "overdue-open", title: "Yesterday", due: now.addingTimeInterval(-86400), dueHasTime: false, isCompleted: false),
            PlannerTask(id: "undated", title: "Someday", due: nil, dueHasTime: false, isCompleted: false),
            PlannerTask(id: "done", title: "Finished", due: now.addingTimeInterval(900), dueHasTime: true, isCompleted: true),
        ]

        XCTAssertEqual(IntentText.openDueTaskCount(from: tasks), 2)

        let summary = IntentText.todaySummary(
            events: [],
            tasks: tasks,
            now: now,
            locale: enUS,
            timeZone: utc
        )
        XCTAssertEqual(summary, "No upcoming events. 2 open tasks due today or overdue.")
    }

    func testAgentsNeedingYouSingularAndPlural() {
        XCTAssertEqual(IntentText.agentsNeedingYou(titles: []), "No agent needs you.")
        XCTAssertEqual(IntentText.agentsNeedingYou(titles: ["lazynotch"]), "1 agent needs you: lazynotch")
        XCTAssertEqual(IntentText.agentsNeedingYou(titles: ["lazynotch", "api"]), "2 agents need you: lazynotch, api")
        XCTAssertEqual(
            IntentText.agentsNeedingYou(titles: ["lazynotch", "api", "web", "worker"]),
            "4 agents need you: lazynotch, api, web, worker"
        )
    }

    @MainActor
    func testWaitingAgentTitlesExcludesNeverTouchProfilesAndNonWaitingSessions() {
        let workDir = URL(fileURLWithPath: "/tmp/notchdeck-intent-test/.claude", isDirectory: true)
        let personalDir = URL(fileURLWithPath: "/tmp/notchdeck-intent-test/.claude-personal", isDirectory: true)
        let excludedKeys: Set<String> = [ClaudeAccountStore.key(for: workDir)]

        let excludedWaiting = SessionData(sessionId: "excluded", provider: .claude, cwd: "/tmp/work-repo")
        excludedWaiting.seedClaudeAccount(configDir: workDir.path)
        excludedWaiting.seed { $0.updateTask(.waiting, now: Date()) }

        let allowedWaiting = SessionData(sessionId: "allowed", provider: .claude, cwd: "/tmp/lazynotch")
        allowedWaiting.seedClaudeAccount(configDir: personalDir.path)
        allowedWaiting.seed { $0.updateTask(.waiting, now: Date()) }

        let working = SessionData(sessionId: "working", provider: .claude, cwd: "/tmp/busy")
        working.seedClaudeAccount(configDir: personalDir.path)
        working.seed { $0.updateTask(.working, now: Date()) }

        let codexWaiting = SessionData(sessionId: "codex", provider: .codex, cwd: "/tmp/api")
        codexWaiting.seed { $0.updateTask(.waiting, now: Date()) }

        let titles = IntentText.waitingAgentTitles(
            from: [excludedWaiting, allowedWaiting, working, codexWaiting],
            excludedAccountKeys: excludedKeys
        ) { $0.projectName }

        XCTAssertEqual(titles, ["lazynotch", "api"])
    }

    func testResolvedFocusMinutesUsesDefaultAndClampsRange() {
        XCTAssertEqual(IntentText.resolvedFocusMinutes(requested: nil, storedDefault: 0), 25)
        XCTAssertEqual(IntentText.resolvedFocusMinutes(requested: nil, storedDefault: -5), 25)
        XCTAssertEqual(IntentText.resolvedFocusMinutes(requested: nil, storedDefault: 45), 45)
        XCTAssertEqual(IntentText.resolvedFocusMinutes(requested: nil, storedDefault: 240), 180)
        XCTAssertEqual(IntentText.resolvedFocusMinutes(requested: 0, storedDefault: 45), 1)
        XCTAssertEqual(IntentText.resolvedFocusMinutes(requested: -10, storedDefault: 45), 1)
        XCTAssertEqual(IntentText.resolvedFocusMinutes(requested: 300, storedDefault: 45), 180)
        XCTAssertEqual(IntentText.resolvedFocusMinutes(requested: 15, storedDefault: 45), 15)
    }

    func testRemindersErrorGuidesUserToDayAndReminders() {
        let message = String(localized: NotchDeckIntentError.remindersAccessRequired.localizedStringResource)
        XCTAssertTrue(message.contains("lazyNotch"))
        XCTAssertTrue(message.contains("Day"))
        XCTAssertTrue(message.contains("Reminders"))
    }

    func testShortcutsProviderExposesFiveShortcuts() {
        XCTAssertEqual(NotchDeckShortcuts.appShortcuts.count, 5)
    }

    private func makeEvent(
        id: String,
        title: String,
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

    private func shortTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = enUS
        formatter.timeZone = utc
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
