import XCTest
@testable import notchi

final class AgentRosterTests: XCTestCase {
    private let kinds = HerdrService.hookedKinds
    private let repo = "/Users/someone/repo"

    private func proc(_ pid: pid_t, _ name: String = "claude", cwd: String? = nil, sessionId: String? = nil, ancestors: [pid_t] = []) -> DiscoveredAgent {
        var agent = DiscoveredAgent(pid: pid, name: name, cwd: cwd ?? repo, mood: .idle, ancestors: ancestors)
        if let sessionId {
            agent.activity = HooklessActivity(sessionId: sessionId, sessionName: nil, startedAt: nil, mood: .idle, model: nil, contextTokens: nil, lastPrompt: nil, lastReply: nil)
        }
        return agent
    }

    private func claim(
        hooked: [AgentRoster.HookedClaim] = [],
        herdr: [HerdrAgent] = [],
        discovered: [DiscoveredAgent] = [],
        livePids: Set<pid_t> = []
    ) -> (herdr: [String], processes: [pid_t]) {
        let result = AgentRoster.claim(hooked: hooked, herdr: herdr, herdrActivity: { _ in nil }, discovered: discovered, hookedKinds: kinds, livePids: livePids)
        return (result.herdr.map { $0.0.paneId }, result.processes.map(\.pid))
    }

    private func hooked(_ cwd: String, pid: pid_t? = nil, pane: String? = nil, _ provider: AgentProvider = .claude) -> AgentRoster.HookedClaim {
        .init(provider: provider, cwd: cwd, pid: pid, herdrPaneId: pane)
    }

    func testHookedPidAndAncestorClaimProcess() {
        let all = [proc(10, cwd: "/a"), proc(11, cwd: "/b", ancestors: [5, 4]), proc(12, cwd: "/c", ancestors: [3])]
        XCTAssertEqual(claim(hooked: [hooked("/x", pid: 10), hooked("/y", pid: 4)], discovered: all, livePids: [10, 4]).processes, [12])
    }

    func testHookedPaneDropsHerdrAgent() {
        let panes = [HerdrAgent(paneId: "p1", kind: "claude", status: "idle", cwd: repo),
                     HerdrAgent(paneId: "p2", kind: "agy", status: "idle", cwd: repo)]
        XCTAssertEqual(claim(hooked: [hooked(repo, pane: "p1")], herdr: panes).herdr, ["p2"])
    }

    func testHookedKindHerdrAgentNeedsActivity() {
        let panes = [HerdrAgent(paneId: "p1", kind: "claude", status: "idle", cwd: repo, sessionId: "s1"),
                     HerdrAgent(paneId: "p2", kind: "claude", status: "idle", cwd: repo)]
        let result = AgentRoster.claim(hooked: [], herdr: panes, herdrActivity: { $0.sessionId == "s1" ? self.proc(1, sessionId: "s1").activity : nil }, discovered: [], hookedKinds: kinds)
        XCTAssertEqual(result.herdr.map { $0.0.paneId }, ["p1"])
    }

    func testHerdrCwdAndKindClaimProcessOnlyForUnhookedKinds() {
        let agy = HerdrAgent(paneId: "p1", kind: "agy", status: "idle", cwd: repo)
        let aider = HerdrAgent(paneId: "p2", kind: "aider", status: "idle", cwd: "/other")
        let all = [proc(10, "agy"), proc(11, "claude"), proc(12, "aider", cwd: "/other"), proc(13, "aider")]
        // A claude pane would not claim by folder (hooked kinds are matched by session id instead).
        let claudePane = HerdrAgent(paneId: "p3", kind: "claude", status: "idle", cwd: repo)
        XCTAssertEqual(claim(herdr: [agy, aider, claudePane], discovered: all).processes, [11, 13])
        // A hooked pane's agent no longer claims anything.
        XCTAssertEqual(claim(hooked: [hooked("/z", pane: "p1")], herdr: [agy], discovered: [proc(10, "agy")]).processes, [10])
    }

    func testHerdrSessionIdClaimsProcess() {
        let pane = HerdrAgent(paneId: "p1", kind: "claude", status: "idle", cwd: "/elsewhere", sessionId: "s1")
        XCTAssertEqual(claim(herdr: [pane], discovered: [proc(10, sessionId: "s1"), proc(11, sessionId: "s2")]).processes, [11])
        XCTAssertEqual(claim(hooked: [hooked("/z", pane: "p1")], herdr: [pane], discovered: [proc(10, sessionId: "s1")]).processes, [10])
    }

    func testHookedSessionsClaimOneDiscoveredAgentEach() {
        let all = [proc(10), proc(11), proc(12, "codex"), proc(13, cwd: "/Users/someone/elsewhere")]

        // Session moved into a subfolder: still claims the agent launched at the repo root, but only one.
        let sub = hooked(repo + "/app")
        XCTAssertEqual(claim(hooked: [sub], discovered: all).processes, [11, 12, 13])

        // Exact folder wins over a related one, and the provider must match.
        let exact = hooked("/Users/someone/elsewhere")
        XCTAssertEqual(claim(hooked: [exact, sub], discovered: all).processes, [11, 12])

        // A sibling folder (repo2 is not inside repo) is not related.
        XCTAssertEqual(claim(hooked: [hooked(repo + "2")], discovered: all).processes.count, 4)
    }

    func testSessionWithLiveKnownPidDoesNotClaimByFolder() {
        XCTAssertEqual(claim(hooked: [hooked(repo, pid: 99)], discovered: [proc(10)], livePids: [99]).processes, [10])
        XCTAssertEqual(claim(hooked: [hooked(repo, pid: 99)], discovered: [proc(10)], livePids: []).processes, [])
    }
}
