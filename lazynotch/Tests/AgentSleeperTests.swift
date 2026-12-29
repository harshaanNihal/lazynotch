import XCTest
@testable import lazynotch

/// Putting idle agents to sleep: only ones lazyNotch started, only when both Claude and lazyNotch call them idle, and off until chosen.
@MainActor
final class AgentSleeperTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let ours = "a8777ae2-20d9-4752-9bca-4b956240cd1b"

    private func open(_ id: String, idle: Bool = true, background: Bool = false) -> BackgroundAgents.OpenSession {
        .init(id: id, pid: 99, isBackground: background, isIdle: idle)
    }

    private func due(_ session: BackgroundAgents.OpenSession, started: [String]? = nil, busy: Bool = false, idleFor: TimeInterval? = 7200) -> Bool {
        !AgentSleeper.due(
            [session], started: started ?? [ours], after: 3600, now: now, isBusy: { _ in busy },
            lastActivity: { [now] _ in idleFor.map { now.addingTimeInterval(-$0) } }
        ).isEmpty
    }

    func testOnlyALongIdleSessionOfOurs() {
        XCTAssertTrue(due(open(ours)))
        XCTAssertTrue(due(open(ours, background: true), started: ["a8777ae2"]), "a background one is known by the start of its id")
        XCTAssertFalse(due(open("b1111111-20d9-4752-9bca-4b956240cd1b")), "someone else's")
        XCTAssertFalse(due(open(ours), started: []))
        XCTAssertFalse(due(open(ours, idle: false)), "Claude says it is busy or waiting")
        XCTAssertFalse(due(open(ours), busy: true), "lazyNotch says it is busy or waiting")
        XCTAssertFalse(due(open(ours), idleFor: 3599))
        XCTAssertFalse(due(open(ours), idleFor: nil), "never without knowing since when")
    }

    func testAPaneThatCouldBeInFrontStays() async {
        let inFront = await AgentSleeper.mayClose(open(ours), known: nil, isTerminalInFront: true)
        XCTAssertFalse(inFront, "lazyNotch can't tell which pane it is in")
        let behind = await AgentSleeper.mayClose(open(ours), known: nil, isTerminalInFront: false)
        XCTAssertTrue(behind)
        let background = await AgentSleeper.mayClose(open(ours, background: true), known: nil, isTerminalInFront: true)
        XCTAssertTrue(background, "it has no pane")
    }

    func testClaudesListIsReadStrictly() {
        let json = Data("""
        [{"sessionId":"a","pid":12,"status":"idle","kind":"interactive"},{"sessionId":"b","pid":13,"status":"busy","state":"done","kind":"background"},
         {"sessionId":"c","pid":14,"status":"waiting"},{"sessionId":"d","pid":15},{"sessionId":"e","pid":0,"status":"idle"},{"sessionId":"f","pid":1,"status":"idle"},{"sessionId":"g","pid":-1,"status":"idle"}]
        """.utf8)
        XCTAssertEqual(BackgroundAgents.openSessions(in: json).map { "\($0.id)\($0.isIdle)" }, ["atrue", "bfalse", "cfalse", "dfalse"])
    }

    func testOffUntilChosenAndOnlyWithDispatch() throws {
        let suite = "AgentSleeperTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertNil(AgentSleeper.choice(in: defaults).duration)
        defaults.set("nonsense", forKey: AgentSleeper.key)
        XCTAssertNil(AgentSleeper.choice(in: defaults).duration)
        defaults.set(SleepRetirement.oneHour.rawValue, forKey: AgentSleeper.key)
        XCTAssertEqual(AgentSleeper.choice(in: defaults).duration, 3600)

        let folder = URL(fileURLWithPath: "/tmp/a folder/.claude", isDirectory: true)
        AgentSleeper.remember("short", configDirectory: folder, in: defaults)
        XCTAssertTrue(AgentSleeper.started(in: defaults).isEmpty, "a short id could match someone else's session")
        AgentSleeper.remember(ours, configDirectory: folder, in: defaults)
        AgentSleeper.remember(ours, configDirectory: folder, in: defaults)
        XCTAssertEqual(AgentSleeper.started(in: defaults).map(\.id), [ours])
        XCTAssertEqual(AgentSleeper.started(in: defaults).first?.configDirectory.path, folder.path)
    }

    func testTheIdClaudePrints() {
        XCTAssertEqual(BackgroundAgents.startedId(in: "Starting background service…\nbackgrounded · ef0169a7\n  claude agents"), "ef0169a7")
        XCTAssertNil(BackgroundAgents.startedId(in: "error"))
        XCTAssertEqual(AgentStartOptions(sessionId: ours).claudeArguments, ["--session-id", ours])
    }
}
