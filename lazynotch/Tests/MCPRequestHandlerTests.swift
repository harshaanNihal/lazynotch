import Foundation
import XCTest
@testable import lazynotch

@MainActor
final class MCPRequestHandlerTests: XCTestCase {
    private func decodeJSON(_ data: Data) throws -> [String: Any] {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func hookedEntry(_ session: SessionData) -> AgentEntry {
        AgentEntry(id: .session(session.sessionKey), source: .hooked(session))
    }

    func testDisabledGateRefusesAllCallsWithoutRunningSideEffects() async throws {
        var signalReceived = false
        var taskAdded = false
        var reloaded = false

        let handler = MCPRequestHandler(
            isEnabled: { false },
            receiveSignal: { _ in signalReceived = true; return true },
            addTask: { _ in
                taskAdded = true
                return nil
            },
            reloadPlanner: { reloaded = true }
        )

        for tool in ["notify", "add_task", "today", "focus_status", "fleet_status"] {
            let reply = await handler.handle(tool: tool, arguments: ["title": "Hello"])
            let json = try decodeJSON(reply)
            XCTAssertNotNil(json["error"] as? String)
        }

        XCTAssertFalse(signalReceived)
        XCTAssertFalse(taskAdded)
        XCTAssertFalse(reloaded)
    }

    func testPlannerToolsAreRefusedWhileDayIsOff() async throws {
        var taskAdded = false
        var reloaded = false
        var focusRead = false
        let handler = MCPRequestHandler(
            isEnabled: { true },
            isDayOn: { false },
            addTask: { _ in
                taskAdded = true
                return nil
            },
            reloadPlanner: { reloaded = true },
            focusState: { _ in
                focusRead = true
                return (.idle, 0)
            }
        )

        for tool in ["add_task", "today", "focus_status"] {
            let json = try decodeJSON(await handler.handle(tool: tool, arguments: ["title": "Hello"]))
            XCTAssertEqual(json["error"] as? String, "Day is off. Turn on Day in lazyNotch Extensions", tool)
        }
        XCTAssertFalse(taskAdded)
        XCTAssertFalse(reloaded)
        XCTAssertFalse(focusRead)

        let notify = try decodeJSON(await handler.handle(tool: "notify", arguments: ["title": "Hello"]))
        XCTAssertEqual(notify["ok"] as? Bool, true, "notify is not a planner tool")
    }

    func testNotifyValidationMatchesSignalDecodeBehaviour() async throws {
        var receivedSignals: [Signal] = []
        let handler = MCPRequestHandler(
            isEnabled: { true }, isDayOn: { true },
            receiveSignal: { receivedSignals.append($0); return true }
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

    func testNotifySaysSoWhenTheSignalWasDropped() async throws {
        let handler = MCPRequestHandler(isEnabled: { true }, isDayOn: { true }, receiveSignal: { _ in false })
        let reply = try decodeJSON(await handler.handle(tool: "notify", arguments: ["title": "Hello"]))
        XCTAssertNil(reply["ok"])
        XCTAssertNotNil(reply["error"] as? String)
    }

    func testAddTaskTitleLimitAndDueDateReply() async throws {
        var addedTitles: [String] = []
        var returnNilTask = false
        let dueComponents = DateComponents(year: 2026, month: 12, day: 4)

        let handler = MCPRequestHandler(
            isEnabled: { true }, isDayOn: { true },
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
        let store = SignalStore(playSound: {})
        let handler = MCPRequestHandler(
            isEnabled: { true }, isDayOn: { true },
            now: { currentNow },
            receiveSignal: { store.receive($0, now: currentNow) },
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
        let handler = MCPRequestHandler(isEnabled: { true }, isDayOn: { true })
        let reply = try decodeJSON(await handler.handle(tool: "start_focus", arguments: [:]))
        XCTAssertNotNil(reply["error"] as? String)
    }

    func testTodayReloadsBeforeSummarizingAndFocusStatusOnlyReportsRunningFocus() async throws {
        var events: [String] = []
        var phase: FocusPhase = .running(kind: .focus, endsAt: Date().addingTimeInterval(900))
        var remaining: TimeInterval = 14 * 60 + 10

        let handler = MCPRequestHandler(
            isEnabled: { true }, isDayOn: { true },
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

    func testFleetStatusRefusedWhileAgentToolsAreOff() async throws {
        var read = false
        let handler = MCPRequestHandler(
            isEnabled: { false },
            fleetEntries: { read = true; return [] }
        )

        let reply = try decodeJSON(await handler.handle(tool: "fleet_status", arguments: [:]))
        XCTAssertNotNil(reply["error"] as? String)
        XCTAssertFalse(read)
    }

    func testFleetStatusReportsFolderNameStateAndMinutesWaitingWithoutPromptOrPaths() async throws {
        let start = Date(timeIntervalSince1970: 1_000_000)
        let secretPrompt = "deploy with the key in ~/.ssh/id_ed25519"

        let waiting = SessionData(sessionId: "waiting", provider: .claude, cwd: "/Users/someone/Private/lazynotch")
        waiting.seed {
            $0.lastUserPrompt = secretPrompt
            $0.updateTask(.waiting, now: start)
        }
        let working = SessionData(sessionId: "working", provider: .codex, cwd: "/Users/someone/code/api")
        working.seed { $0.updateTask(.working, now: start) }
        let t3 = SessionData(sessionId: "t3", provider: .claude, cwd: "/Users/someone/.t3/scratch/2026-12-18-secret-deploy-words-0123abcd")
        t3.seed { $0.updateTask(.idle, now: start) }

        let handler = MCPRequestHandler(
            isEnabled: { true }, isDayOn: { true },
            now: { start.addingTimeInterval(7 * 60 + 30) },
            fleetEntries: { [waiting, working, t3].map { self.hookedEntry($0) } },
            showHooklessAgents: { true },
            excludedAccountKeys: { [] }
        )

        let replyData = await handler.handle(tool: "fleet_status", arguments: [:])
        let text = try XCTUnwrap(String(data: replyData, encoding: .utf8))
        XCTAssertFalse(text.contains("/Users"))
        XCTAssertFalse(text.contains("secret"))
        XCTAssertFalse(text.contains("ssh"))

        let agents = try XCTUnwrap(try decodeJSON(replyData)["agents"] as? [[String: Any]])
        XCTAssertEqual(agents.count, 3)
        XCTAssertEqual(agents[0]["project"] as? String, "lazynotch")
        XCTAssertEqual(agents[0]["provider"] as? String, "claude")
        XCTAssertEqual(agents[0]["state"] as? String, "needs-you")
        XCTAssertEqual(agents[0]["minutesWaiting"] as? Int, 7)
        XCTAssertEqual(agents[1]["project"] as? String, "api")
        XCTAssertEqual(agents[1]["provider"] as? String, "codex")
        XCTAssertEqual(agents[1]["state"] as? String, "working")
        XCTAssertTrue(agents[1]["minutesWaiting"] is NSNull)
        XCTAssertEqual(agents[2]["project"] as? String, "scratch")
        XCTAssertEqual(agents[2]["state"] as? String, "idle")
    }

    func testFleetStatusOmitsSessionsFromExcludedAccounts() async throws {
        let workDir = URL(fileURLWithPath: "/tmp/notchdeck-fleet-test/.claude", isDirectory: true)
        let personalDir = URL(fileURLWithPath: "/tmp/notchdeck-fleet-test/.claude-personal", isDirectory: true)

        let excluded = SessionData(sessionId: "excluded", provider: .claude, cwd: "/tmp/work-repo")
        excluded.seedClaudeAccount(configDir: workDir.path)
        excluded.seed { $0.updateTask(.waiting, now: Date()) }

        let allowed = SessionData(sessionId: "allowed", provider: .claude, cwd: "/tmp/lazynotch")
        allowed.seedClaudeAccount(configDir: personalDir.path)
        allowed.seed { $0.updateTask(.working, now: Date()) }

        let handler = MCPRequestHandler(
            isEnabled: { true }, isDayOn: { true },
            fleetEntries: { [excluded, allowed].map { self.hookedEntry($0) } },
            excludedAccountKeys: { [ClaudeAccountStore.key(for: workDir)] }
        )

        let reply = await handler.handle(tool: "fleet_status", arguments: [:])
        let agents = try XCTUnwrap(try decodeJSON(reply)["agents"] as? [[String: Any]])
        XCTAssertEqual(agents.compactMap { $0["project"] as? String }, ["lazynotch"])
    }

    func testFleetStatusIncludesHooklessAgentsOnlyWhenSettingIsOn() async throws {
        let hooked = SessionData(sessionId: "hooked", provider: .claude, cwd: "/tmp/hooked-repo")
        hooked.seed { $0.updateTask(.idle, now: Date()) }
        let herdr = HerdrAgent(paneId: "p1", kind: "codex", status: "working", cwd: "/tmp/herdr-repo")
        let process = DiscoveredAgent(pid: 42, name: "claude", cwd: "/tmp/proc-repo", mood: .idle)
        let entries: [AgentEntry] = [
            hookedEntry(hooked),
            AgentEntry(id: .herdrPane("p1"), source: .herdr(herdr, activity: nil)),
            AgentEntry(id: .process(42), source: .process(process)),
        ]

        func projects(showHookless: Bool) async throws -> [String] {
            let handler = MCPRequestHandler(
                isEnabled: { true }, isDayOn: { true },
                fleetEntries: { entries },
                showHooklessAgents: { showHookless }
            )
            let reply = await handler.handle(tool: "fleet_status", arguments: [:])
        let agents = try XCTUnwrap(try decodeJSON(reply)["agents"] as? [[String: Any]])
            return agents.compactMap { $0["project"] as? String }
        }

        let hookedOnly = try await projects(showHookless: false)
        XCTAssertEqual(hookedOnly, ["hooked-repo"])

        let withHookless = try await projects(showHookless: true)
        XCTAssertEqual(withHookless, ["hooked-repo", "herdr-repo", "proc-repo"])
    }
}
