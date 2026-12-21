import XCTest
@testable import lazynotch

final class HerdrTests: XCTestCase {
    func testParsesAgentListAndMapsStatusToMood() {
        let json = """
        {"result":{"agents":[
          {"agent":"agy","agent_status":"blocked","cwd":"/Users/me/app","pane_id":"w1:p2"},
          {"agent":"claude","agent_status":"working","cwd":"/Users/me/api","pane_id":"w1:p3"},
          {"agent_status":"idle"}
        ]}}
        """
        let agents = HerdrAgent.parseList(Data(json.utf8))
        XCTAssertEqual(agents.map(\.paneId), ["w1:p2", "w1:p3"])
        XCTAssertEqual(agents[0].mood, .needsYou)
        XCTAssertEqual(agents[1].mood, .working)
        XCTAssertEqual(ExpandedPanelView.folderName(agents[0].cwd, fallback: agents[0].kind), "app")
        XCTAssertEqual(agents[0].kind, "agy")
    }

    func testGarbageYieldsNoAgents() {
        XCTAssertTrue(HerdrAgent.parseList(Data("not json".utf8)).isEmpty)
    }

    func testHookEnvelopeCarriesHerdrPane() throws {
        let json = """
        {"session_id":"s","cwd":"/tmp","event":"SessionStart","status":"ok","herdr_pane_id":"w7:p1"}
        """
        let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: Data(json.utf8))
        XCTAssertEqual(envelope.herdrPaneId, "w7:p1")
    }

    func testDoneAgentsAreUnseenUntilFocusedInAFrontTerminal() {
        let json = """
        {"result":{"agents":[
          {"agent":"claude","agent_status":"done","cwd":"/a","pane_id":"p1","focused":false},
          {"agent":"claude","agent_status":"done","cwd":"/b","pane_id":"p2","focused":true},
          {"agent":"claude","agent_status":"working","cwd":"/c","pane_id":"p3"}
        ]}}
        """
        let parsed = HerdrAgent.parseList(Data(json.utf8))
        var seen: Set<String> = []
        // Focused, but the terminal isn't in front: still unseen.
        XCTAssertEqual(HerdrAgent.resolveDone(parsed, seenDone: &seen, terminalInFront: false).map(\.unseen), [true, true, false])
        XCTAssertEqual(HerdrAgent.resolveDone(parsed, seenDone: &seen, terminalInFront: true).map(\.unseen), [true, false, false])
        // Once seen, it stays seen while it stays done, then is forgotten when it leaves done.
        let unfocused = parsed.map { var a = $0; a.focused = false; return a }
        XCTAssertEqual(HerdrAgent.resolveDone(unfocused, seenDone: &seen, terminalInFront: true).map(\.unseen), [true, false, false])
        var working = unfocused[1]; working = HerdrAgent(paneId: "p2", kind: "claude", status: "working", cwd: "/b")
        _ = HerdrAgent.resolveDone([working], seenDone: &seen, terminalInFront: true)
        XCTAssertTrue(seen.isEmpty)
        XCTAssertEqual(parsed[0].mood, .idle)
    }
}
