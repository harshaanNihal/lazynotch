import XCTest
@testable import lazynotch

/// `SessionStore.agents`: the hooked sessions plus whatever Herdr and the process scan found, deduped at read time.
/// Discovery inputs are injected, so nothing here runs `ps`, calls Herdr or reads user state.
@MainActor
final class SessionStoreAgentsTests: XCTestCase {
    private let repo = "/Users/someone/repo"
    private var inputs = HooklessInputs()
    private var reads = 0

    override func setUp() async throws {
        try await super.setUp()
        SessionStore.shared.setClaudeAccountObserverForTesting { _, _ in }
        SessionStore.shared.setLastUsedProviderRecorderForTesting { _ in }
        SessionStore.shared.setHostBundleIdentifierResolverForTesting { _ in nil }
        SessionStore.shared.hooklessInputs = { [unowned self] in
            reads += 1
            return inputs
        }
    }

    override func tearDown() async throws {
        SessionStore.shared.sessions.keys.forEach { SessionStore.shared.dismissSession($0) }
        SessionStore.shared.resetHostBundleIdentifierResolverForTesting()
        SessionStore.shared.resetTestingHooks()
        try await super.tearDown()
    }

    private func proc(_ pid: pid_t, _ name: String = "claude", cwd: String? = nil, sessionId: String? = nil, ancestors: [pid_t] = []) -> DiscoveredAgent {
        var agent = DiscoveredAgent(pid: pid, name: name, cwd: cwd ?? repo, mood: .idle, ancestors: ancestors)
        if let sessionId { agent.activity = activity(sessionId) }
        return agent
    }

    private func activity(_ sessionId: String) -> HooklessActivity {
        HooklessActivity(sessionId: sessionId, sessionName: nil, startedAt: nil, mood: .idle, model: nil, contextTokens: nil, lastPrompt: nil, lastReply: nil)
    }

    @discardableResult
    private func hook(_ cwd: String, pid: Int? = nil, pane: String? = nil, session: String = "agents-\(UUID().uuidString)", _ provider: AgentProvider = .claude) -> SessionData {
        SessionStore.shared.process(hookObservation(
            provider: provider,
            rawSessionId: session,
            transcriptPath: nil,
            cwd: cwd,
            event: .sessionStarted,
            claudeProcessId: provider == .claude ? pid : nil,
            herdrPaneId: pane,
            codexProcessId: provider == .codex ? pid : nil
        ))
    }

    private var processes: [pid_t] {
        SessionStore.shared.agents.compactMap { if case .process(let agent) = $0.source { agent.pid } else { nil } }
    }

    private var panes: [String] {
        SessionStore.shared.agents.compactMap { if case .herdr(let agent, _) = $0.source { agent.paneId } else { nil } }
    }

    func testHookedPidAndAncestorClaimProcess() {
        inputs.discovered = [proc(10, cwd: "/a"), proc(11, cwd: "/b", ancestors: [5, 4]), proc(12, cwd: "/c", ancestors: [3])]
        hook("/x", pid: 10)
        hook("/y", pid: 4)
        XCTAssertEqual(processes, [12])
    }

    func testHookedPaneDropsHerdrAgent() {
        inputs.herdr = [HerdrAgent(paneId: "p1", kind: "claude", status: "idle", cwd: repo),
                        HerdrAgent(paneId: "p2", kind: "agy", status: "idle", cwd: repo)]
        hook(repo, pane: "p1")
        XCTAssertEqual(panes, ["p2"])
    }

    func testHookedSessionIdDropsHerdrAgentWithoutPaneId() {
        inputs.herdr = [HerdrAgent(paneId: "p1", kind: "claude", status: "idle", cwd: repo, sessionId: "s1")]
        inputs.activities = ["s1": activity("s1")]
        hook(repo, session: "s1")
        XCTAssertEqual(panes, [])
    }

    func testHookedKindHerdrAgentNeedsActivity() {
        inputs.herdr = [HerdrAgent(paneId: "p1", kind: "claude", status: "idle", cwd: repo, sessionId: "s1"),
                        HerdrAgent(paneId: "p2", kind: "claude", status: "idle", cwd: repo)]
        inputs.activities = ["s1": activity("s1")]
        XCTAssertEqual(panes, ["p1"])
    }

    func testHerdrCwdAndKindClaimProcessOnlyForUnhookedKinds() {
        inputs.herdr = [HerdrAgent(paneId: "p1", kind: "agy", status: "idle", cwd: repo),
                        HerdrAgent(paneId: "p2", kind: "aider", status: "idle", cwd: "/other"),
                        HerdrAgent(paneId: "p3", kind: "claude", status: "idle", cwd: repo)]
        inputs.discovered = [proc(10, "agy"), proc(11, "claude"), proc(12, "aider", cwd: "/other"), proc(13, "aider")]
        // A claude pane does not claim by folder (hooked kinds are matched by session id instead).
        XCTAssertEqual(processes, [11, 13])
        // A hooked pane's agent claims nothing.
        hook("/z", pane: "p1")
        XCTAssertEqual(processes, [10, 11, 13])
    }

    func testHerdrSessionIdClaimsProcess() {
        inputs.herdr = [HerdrAgent(paneId: "p1", kind: "claude", status: "idle", cwd: "/elsewhere", sessionId: "s1")]
        inputs.discovered = [proc(10, sessionId: "s1"), proc(11, sessionId: "s2")]
        inputs.activities = ["s1": activity("s1")]
        XCTAssertEqual(processes, [11])
        hook("/z", pane: "p1")
        XCTAssertEqual(processes, [10, 11])
    }

    func testHookedSessionsWithNoPidClaimOneDiscoveredAgentEach() {
        inputs.discovered = [proc(10), proc(11), proc(12, "codex"), proc(13, cwd: "/Users/someone/elsewhere")]
        // Session moved into a subfolder: still claims the agent launched at the repo root, but only one.
        hook(repo + "/app")
        XCTAssertEqual(processes, [11, 12, 13])
        // Exact folder wins over a related one, and the provider must match.
        hook("/Users/someone/elsewhere")
        XCTAssertEqual(processes, [11, 12])
    }

    func testSiblingFolderIsNotRelated() {
        inputs.discovered = [proc(10), proc(11)]
        hook(repo + "2")
        XCTAssertEqual(processes, [10, 11])
    }

    func testSessionWithPidNeverClaimsByFolder() {
        inputs.discovered = [proc(10)]
        hook(repo, pid: 99)
        XCTAssertEqual(processes, [10])
    }

    func testOrcaHostedClaudeIsClaimedByHookedSessionNotDuplicated() {
        inputs.discovered = [DiscoveredAgent(pid: 37207, name: "claude", cwd: repo, mood: .idle, ancestors: [37205])]
        XCTAssertEqual(processes, [37207], "no hooked session: the Orca chat is shown")
        hook(repo, pid: 37207)
        XCTAssertEqual(processes, [], "hooked session with the same pid claims it")
    }

    func testHookRemovesTheProcessCreatureWithoutAScan() {
        inputs.discovered = [proc(10)]
        XCTAssertEqual(SessionStore.shared.agents.map(\.id), [.process(10)])

        let session = hook(repo)

        XCTAssertEqual(SessionStore.shared.agents.map(\.id), [.session(session.sessionKey)])
    }

    func testEntriesListHookedThenHerdrThenProcesses() {
        inputs.herdr = [HerdrAgent(paneId: "p2", kind: "agy", status: "idle", cwd: repo)]
        inputs.discovered = [proc(10, "aider", cwd: "/other")]
        let session = hook("/elsewhere")
        XCTAssertEqual(SessionStore.shared.agents.map(\.id), [.session(session.sessionKey), .herdrPane("p2"), .process(10)])
        XCTAssertEqual(SessionStore.shared.agents.map(\.id.raw), [session.sessionKey.stableId, "herdr:p2", "proc:10"])
    }

    func testClaimIsReusedUntilAnInputChanges() {
        inputs.discovered = [proc(10)]
        let first = SessionStore.shared.agents
        XCTAssertEqual(SessionStore.shared.agents.map(\.id), first.map(\.id))
        XCTAssertNotNil(SessionStore.shared.rosterCache)
        let key = SessionStore.shared.rosterCache?.key

        inputs.discovered = [proc(10), proc(11)]
        XCTAssertEqual(processes, [10, 11])
        XCTAssertNotEqual(SessionStore.shared.rosterCache?.key, key)
    }
}
