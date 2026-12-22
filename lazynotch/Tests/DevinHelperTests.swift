import Foundation
import os
import XCTest
@testable import lazynotch

final class DevinHelperReaderTests: XCTestCase {
    func testReadsEachHelpersProgressAndToolCallsFromItsOwnMessages() throws {
        let database = try makeDatabase("""
            INSERT INTO message_nodes (session_id, node_id, parent_node_id, chat_message) VALUES
              ('s', 1, NULL, '{"role":"user","content":"Count txt files"}'),
              ('s', 2, 1, '{"role":"assistant","tool_calls":[{"id":"call-1"},{"id":"call-2"}]}'),
              ('s', 3, 2, '{"role":"tool","tool_call_id":"call-1"}'),
              ('s', 4, 3, '{"role":"assistant","content":"2"}'),
              ('s', 5, NULL, '{"role":"user","content":"Count md files"}'),
              ('s', 6, 5, '{"role":"assistant","tool_calls":[{"id":"call-3"}]}'),
              ('s', 7, NULL, '{"role":"user","content":"Count json files"}'),
              ('other', 4, NULL, '{"role":"user","content":"Another session"}');
            INSERT INTO subagent_heads VALUES
              ('s', 'finished', 4, 1000), ('s', 'running', 6, 1000), ('s', 'starting', 7, 1000),
              ('s', 'from-an-earlier-turn', 4, 999), ('other', 'another-sessions', 4, 1000);
            """)

        let helpers = DevinHelperReader.helpers(ofSession: "s", activeSince: Date(timeIntervalSince1970: 1000), databaseURL: database)

        XCTAssertEqual(helpers, [
            DevinHelper(id: "finished", isFinished: true, toolUseIds: ["call-1", "call-2"]),
            DevinHelper(id: "running", isFinished: false, toolUseIds: ["call-3"]),
            DevinHelper(id: "starting", isFinished: false, toolUseIds: []),
        ])
    }

    func testFindsNoHelpersWithoutADatabase() {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).db")

        XCTAssertTrue(DevinHelperReader.helpers(ofSession: "s", activeSince: .distantPast, databaseURL: missing).isEmpty)
    }

    private func makeDatabase(_ rows: String) throws -> URL {
        let database = FileManager.default.temporaryDirectory.appendingPathComponent("devin-\(UUID().uuidString).db")
        addTeardownBlock { try? FileManager.default.removeItem(at: database) }
        let sqlite = Process()
        sqlite.executableURL = URL(fileURLWithPath: "/usr/bin/sqlite3")
        sqlite.arguments = [database.path, """
            CREATE TABLE message_nodes (session_id TEXT, node_id INTEGER, parent_node_id INTEGER, chat_message TEXT);
            CREATE TABLE subagent_heads (session_id TEXT, agent_id TEXT, chain_node_id INTEGER, updated_at INTEGER);
            \(rows)
            """]
        try sqlite.run()
        sqlite.waitUntilExit()
        XCTAssertEqual(sqlite.terminationStatus, 0, "precondition: the database was created")
        return database
    }
}

/// Devin helpers: no hooks of their own, so Devin's database says which tool calls are theirs and when they end.
@MainActor
final class DevinHelperFollowTests: XCTestCase {
    private static let helperInput: [String: AnyCodable] = ["title": AnyCodable("Count txt files"), "prompt": AnyCodable("Count them")]

    override func setUp() async throws {
        try await super.setUp()
        SessionStore.shared.setClaudeAccountObserverForTesting { _, _ in }
        SessionStore.shared.setLastUsedProviderRecorderForTesting { _ in }
        LazyNotchStateMachine.shared.dependencies.devinHelperCheckInterval = .milliseconds(50)
    }

    override func tearDown() async throws {
        Array(SessionStore.shared.sessions.keys).forEach { SessionStore.shared.dismissSession($0) }
        SessionStore.shared.resetTestingHooks()
        LazyNotchStateMachine.shared.resetTestingHooks()
        try await super.tearDown()
    }

    func testAHelperTakesItsToolCallsOutOfTheParentsFeedAndFinishes() async {
        let key = ProviderSessionKey(provider: .devin, rawSessionId: "devin-helper-\(UUID().uuidString)")
        let isFinished = OSAllocatedUnfairLock(initialState: false)
        LazyNotchStateMachine.shared.dependencies.readDevinHelpers = { _, _ in
            [DevinHelper(id: "agent-1", isFinished: isFinished.withLock { $0 }, toolUseIds: ["call-1"])]
        }

        send(.preToolUse, to: key, tool: "Task", toolUseId: "run-1", input: Self.helperInput)
        // Devin reports a helper's tool calls as if its parent made them.
        send(.preToolUse, to: key, tool: "Glob", toolUseId: "call-1")
        send(.postToolUse, to: key, tool: "Glob", toolUseId: "call-1")
        let session = SessionStore.shared.session(for: key)
        let moved = await waitUntil { session?.lifecycle.helpers["agent-1"]?.events.isEmpty == false }

        XCTAssertTrue(moved)
        XCTAssertEqual(session?.lifecycle.helpers["agent-1"]?.title, "Count txt files")
        XCTAssertEqual(session?.lifecycle.helpers["agent-1"]?.events.map(\.tool), ["Glob"])
        XCTAssertEqual(session?.recentEvents.map(\.toolUseId), ["run-1"])

        isFinished.withLock { $0 = true }
        let finished = await waitUntil { session?.runningHelpers.isEmpty == true }
        XCTAssertTrue(finished)
    }

    func testABackgroundHelperKeepsItsNameWhenItsParentStopsRightAway() async {
        let key = ProviderSessionKey(provider: .devin, rawSessionId: "devin-quick-stop-\(UUID().uuidString)")
        LazyNotchStateMachine.shared.dependencies.readDevinHelpers = { _, _ in
            [DevinHelper(id: "agent-1", isFinished: false, toolUseIds: [])]
        }

        send(.preToolUse, to: key, tool: "Task", toolUseId: "run-1", input: Self.helperInput)
        send(.postToolUse, to: key, tool: "Task", toolUseId: "run-1", input: Self.helperInput, spawnedAgentId: "agent-1")
        send(.stop, to: key)
        let session = SessionStore.shared.session(for: key)
        _ = await waitUntil { session?.runningHelpers.isEmpty == false }

        XCTAssertEqual(session?.lifecycle.helpers["agent-1"]?.title, "Count txt files")
    }

    func testALateResultOfAHelperThatAlreadyFinishedDoesNotShowItRunning() async {
        let key = ProviderSessionKey(provider: .devin, rawSessionId: "devin-late-result-\(UUID().uuidString)")
        LazyNotchStateMachine.shared.dependencies.readDevinHelpers = { _, _ in
            [DevinHelper(id: "agent-1", isFinished: true, toolUseIds: [])]
        }
        send(.preToolUse, to: key, tool: "Task", toolUseId: "run-1", input: Self.helperInput)
        let session = SessionStore.shared.session(for: key)
        let finished = await waitUntil { session?.lifecycle.finishedHelpers["agent-1"] != nil }
        XCTAssertTrue(finished, "precondition: the helper finished")

        send(.postToolUse, to: key, tool: "Task", toolUseId: "run-1", input: Self.helperInput, spawnedAgentId: "agent-1")

        XCTAssertEqual(session?.runningHelpers.isEmpty, true)
    }

    private func send(
        _ event: NormalizedAgentEvent,
        to key: ProviderSessionKey,
        tool: String? = nil,
        toolUseId: String? = nil,
        input: [String: AnyCodable]? = nil,
        spawnedAgentId: String? = nil
    ) {
        LazyNotchStateMachine.shared.handleEvent(hookObservation(
            provider: .devin,
            rawSessionId: key.rawSessionId,
            transcriptPath: nil,
            cwd: "/tmp",
            event: event,
            tool: tool,
            toolInput: input,
            toolUseId: toolUseId,
            interactive: true,
            spawnedAgentId: spawnedAgentId
        ))
    }

    private func waitUntil(timeout: TimeInterval = 20, _ condition: @escaping () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(25))
        }
        return condition()
    }
}
