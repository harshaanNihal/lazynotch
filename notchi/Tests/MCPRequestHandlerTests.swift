import Foundation
import XCTest
@testable import notchi

@MainActor
final class MCPRequestHandlerTests: XCTestCase {
    private func decodeJSON(_ data: Data) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    func testDisabledGateRefusesAllCallsWithoutRunningSideEffects() async throws {
        var signalReceived = false
        var taskAdded = false
        var reloaded = false

        let handler = MCPRequestHandler(
            isEnabled: { false },
            receiveSignal: { _ in signalReceived = true },
            addTask: { _ in
                taskAdded = true
                return nil
            },
            reloadPlanner: { reloaded = true }
        )

        for tool in ["notify", "add_task", "today", "focus_status"] {
            let reply = await handler.handle(tool: tool, arguments: ["title": "Hello"])
            let json = try decodeJSON(reply)
            XCTAssertNotNil(json["error"] as? String)
        }

        XCTAssertFalse(signalReceived)
        XCTAssertFalse(taskAdded)
        XCTAssertFalse(reloaded)
    }

    func testNotifyValidationMatchesSignalDecodeBehaviour() async throws {
        var receivedSignals: [Signal] = []
        let handler = MCPRequestHandler(
            isEnabled: { true },
            receiveSignal: { receivedSignals.append($0) }
        )

        let emptyReply = try decodeJSON(await handler.handle(tool: "notify", arguments: ["title": "   "]))
        XCTAssertNotNil(emptyReply["error"] as? String)
        XCTAssertTrue(receivedSignals.isEmpty)

        let longTitle = String(repeating: "a", count: 100)
        let badURLReply = try decodeJSON(await handler.handle(tool: "notify", arguments: [
            "title": longTitle,
            "url": "file:///etc/passwd",
            "level": "alert",
        ]))
        XCTAssertEqual(badURLReply["ok"] as? Bool, true)
        XCTAssertEqual((badURLReply["title"] as? String)?.count, 80)
        XCTAssertNil(badURLReply["url"])

        let firstSignal = try XCTUnwrap(receivedSignals.last)
        XCTAssertEqual(firstSignal.title.count, 80)
        XCTAssertNil(firstSignal.url)
        XCTAssertEqual(firstSignal.level, .alert)

        let webURLReply = try decodeJSON(await handler.handle(tool: "notify", arguments: [
            "title": "PR ready",
            "url": "https://github.com/org/repo/pull/1",
        ]))
        XCTAssertEqual(webURLReply["ok"] as? Bool, true)
        XCTAssertEqual(webURLReply["url"] as? String, "https://github.com/org/repo/pull/1")
        XCTAssertEqual(receivedSignals.last?.url?.absoluteString, "https://github.com/org/repo/pull/1")
    }

    func testAddTaskTitleLimitAndDueDateReply() async throws {
        var addedTitles: [String] = []
        var returnNilTask = false
        let dueComponents = DateComponents(year: 2026, month: 12, day: 4)

        let handler = MCPRequestHandler(
            isEnabled: { true },
            addTask: { title in
                addedTitles.append(title)
                if returnNilTask { return nil }
                return TaskPhrase(title: "Review PR", due: dueComponents, hasTime: false)
            }
        )

        let tooLong = String(repeating: "x", count: 201)
        let tooLongReply = try decodeJSON(await handler.handle(tool: "add_task", arguments: ["title": tooLong]))
        XCTAssertNotNil(tooLongReply["error"] as? String)
        XCTAssertTrue(addedTitles.isEmpty)

        let exactMax = String(repeating: "x", count: 200)
        let okReply = try decodeJSON(await handler.handle(tool: "add_task", arguments: ["title": exactMax]))
        XCTAssertEqual(okReply["ok"] as? Bool, true)
        XCTAssertEqual(okReply["title"] as? String, "Review PR")
        XCTAssertEqual(okReply["due"] as? String, "2026-12-04")
        XCTAssertEqual(okReply["hasTime"] as? Bool, false)

        returnNilTask = true
        let failedReply = try decodeJSON(await handler.handle(tool: "add_task", arguments: ["title": "Call Alex"]))
        XCTAssertNotNil(failedReply["error"] as? String)
    }

    func testRateLimitIsTenPerMinutePerTool() async throws {
        var currentNow = Date(timeIntervalSince1970: 1_000)
        let handler = MCPRequestHandler(
            isEnabled: { true },
            now: { currentNow },
            receiveSignal: { _ in },
            addTask: { TaskPhrase(title: $0, due: nil, hasTime: false) }
        )

        for index in 1...10 {
            let reply = try decodeJSON(await handler.handle(tool: "notify", arguments: ["title": "Msg \(index)"]))
            XCTAssertEqual(reply["ok"] as? Bool, true)
        }

        let eleventhNotify = try decodeJSON(await handler.handle(tool: "notify", arguments: ["title": "Msg 11"]))
        XCTAssertNotNil(eleventhNotify["error"] as? String)

        // add_task has its own independent 10/min budget.
        let firstTask = try decodeJSON(await handler.handle(tool: "add_task", arguments: ["title": "Task 1"]))
        XCTAssertEqual(firstTask["ok"] as? Bool, true)

        // Advancing 60 seconds resets the notify window.
        currentNow = currentNow.addingTimeInterval(60)
        let afterWindow = try decodeJSON(await handler.handle(tool: "notify", arguments: ["title": "Msg 12"]))
        XCTAssertEqual(afterWindow["ok"] as? Bool, true)
    }

    func testUnknownToolRejected() async throws {
        let handler = MCPRequestHandler(isEnabled: { true })
        let reply = try decodeJSON(await handler.handle(tool: "start_focus", arguments: [:]))
        XCTAssertNotNil(reply["error"] as? String)
    }

    func testTodayReloadsBeforeSummarizingAndFocusStatusOnlyReportsRunningFocus() async throws {
        var events: [String] = []
        var phase: FocusPhase = .running(kind: .focus, endsAt: Date().addingTimeInterval(900))
        var remaining: TimeInterval = 14 * 60 + 10

        let handler = MCPRequestHandler(
            isEnabled: { true },
            reloadPlanner: { events.append("reload") },
            todaySummary: {
                events.append("summary")
                return "No upcoming events. 1 open task due today or overdue."
            },
            focusState: { _ in (phase, remaining) }
        )

        let todayReply = try decodeJSON(await handler.handle(tool: "today", arguments: [:]))
        XCTAssertEqual(events, ["reload", "summary"])
        XCTAssertEqual(todayReply["summary"] as? String, "No upcoming events. 1 open task due today or overdue.")

        let runningFocus = try decodeJSON(await handler.handle(tool: "focus_status", arguments: [:]))
        XCTAssertEqual(runningFocus["inFocus"] as? Bool, true)
        XCTAssertEqual(runningFocus["minutesLeft"] as? Int, 15)

        phase = .running(kind: .rest, endsAt: Date().addingTimeInterval(300))
        remaining = 300
        let runningRest = try decodeJSON(await handler.handle(tool: "focus_status", arguments: [:]))
        XCTAssertEqual(runningRest["inFocus"] as? Bool, false)
        XCTAssertTrue(runningRest["minutesLeft"] is NSNull)

        phase = .paused(kind: .focus, remaining: 600)
        let pausedFocus = try decodeJSON(await handler.handle(tool: "focus_status", arguments: [:]))
        XCTAssertEqual(pausedFocus["inFocus"] as? Bool, false)
        XCTAssertTrue(pausedFocus["minutesLeft"] is NSNull)

        phase = .idle
        let idle = try decodeJSON(await handler.handle(tool: "focus_status", arguments: [:]))
        XCTAssertEqual(idle["inFocus"] as? Bool, false)
        XCTAssertTrue(idle["minutesLeft"] is NSNull)
    }
}
