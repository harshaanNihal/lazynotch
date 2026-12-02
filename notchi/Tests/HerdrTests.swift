import XCTest
@testable import notchi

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
}
