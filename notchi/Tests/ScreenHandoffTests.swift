import XCTest
@testable import notchi

@MainActor
final class ScreenHandoffTests: XCTestCase {
    private let tmux = TerminalTarget.tmux(socket: "/tmp/s", pane: "%1")

    private let session = AgentID.session(ProviderSessionKey(provider: .claude, rawSessionId: "1"))

    func testOnlyAgentsWithAKnownTerminalTakeAScreenshot() {
        XCTAssertEqual(ScreenHandoff.target(id: session, mood: .working, sessionTarget: tmux), tmux)
        XCTAssertNil(ScreenHandoff.target(id: session, mood: .idle, sessionTarget: nil))
        XCTAssertNil(ScreenHandoff.target(id: .process(4242), mood: .idle, sessionTarget: nil))
        XCTAssertEqual(ScreenHandoff.target(id: .herdrPane("w1-p2"), mood: .idle, sessionTarget: nil), .herdr(paneId: "w1-p2"))
    }

    func testAnAgentWaitingOnAQuestionRefusesTheDrop() {
        XCTAssertNil(ScreenHandoff.target(id: session, mood: .needsYou, sessionTarget: tmux))
        XCTAssertNil(ScreenHandoff.target(id: .herdrPane("w1-p2"), mood: .needsYou, sessionTarget: nil))
    }
}
