import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class PromptLineTests: XCTestCase {
    func testAgentPrefixCarriesTheRestOverAsTheTask() {
        XCTAssertEqual(AskStore.agentTask(in: "> agent fix the login test"), "fix the login test")
        XCTAssertEqual(AskStore.agentTask(in: "  >AGENT  fix it"), "fix it")
        XCTAssertEqual(AskStore.agentTask(in: "> agent"), "")
        XCTAssertEqual(AskStore.agentTask(in: "> agent "), "")
        XCTAssertEqual(AskStore.agentTask(in: "> agent line one\nline two"), "line one\nline two")
    }

    func testOtherLinesStayRewriteInstructions() {
        XCTAssertNil(AskStore.agentTask(in: "> task buy milk"))
        XCTAssertNil(AskStore.agentTask(in: "> agentic workflows"))
        XCTAssertNil(AskStore.agentTask(in: "> agen"))
        XCTAssertNil(AskStore.agentTask(in: "make the agent friendlier"))
        XCTAssertNil(AskStore.agentTask(in: ""))
    }

    func testTypingTheAgentPrefixMovesTheLineToDispatch() {
        let saved = DispatchStore.shared.task
        defer { DispatchStore.shared.task = saved }
        let store = AskStore(runner: { _ in "" })
        store.instruction = "> agent fix the login test"
        store.switchToAgentModeIfPrefixed()
        XCTAssertTrue(store.isAgentMode)
        XCTAssertEqual(store.instruction, "")
        XCTAssertEqual(DispatchStore.shared.task, "fix the login test")

        let plain = AskStore(runner: { _ in "" })
        plain.instruction = "shorter please"
        plain.switchToAgentModeIfPrefixed()
        XCTAssertFalse(plain.isAgentMode)
        XCTAssertEqual(plain.instruction, "shorter please")
    }

    func testOnePromptTabNamedForWhatItDoes() {
        XCTAssertEqual(PanelPageTabs.promptTabTitle(showRewrite: true, showDispatch: true, canDispatch: true), "Rewrite")
        XCTAssertEqual(PanelPageTabs.promptTabTitle(showRewrite: true, showDispatch: false, canDispatch: false), "Rewrite")
        XCTAssertEqual(PanelPageTabs.promptTabTitle(showRewrite: false, showDispatch: true, canDispatch: true), "Dispatch")
        XCTAssertNil(PanelPageTabs.promptTabTitle(showRewrite: false, showDispatch: true, canDispatch: false))
        XCTAssertNil(PanelPageTabs.promptTabTitle(showRewrite: false, showDispatch: false, canDispatch: true))
    }
}
