import Foundation
import XCTest
@testable import lazynotch

/// Pins `NormalizedAgentEvent.marksBusy` against the status maps the three hook scripts used to send.
/// Swift used to read only three facts from those strings: busy = status not in {waiting_for_input, ended}.
final class AgentStatusTableTests: XCTestCase {
    private let claudeMap: [String: String] = [
        "UserPromptSubmit": "processing", "PreCompact": "compacting", "SessionStart": "waiting_for_input",
        "SessionEnd": "ended", "PreToolUse": "running_tool", "PostToolUse": "processing",
        "PermissionRequest": "waiting_for_input", "Stop": "waiting_for_input",
        "SubagentStart": "processing", "SubagentStop": "waiting_for_input",
        "PostToolUseFailure": "processing",
    ]
    private let codexMap: [String: String] = [
        "SessionStart": "waiting_for_input", "UserPromptSubmit": "processing", "Stop": "waiting_for_input",
    ]
    private let devinMap: [String: String] = [
        "UserPromptSubmit": "processing", "SessionStart": "waiting_for_input", "SessionEnd": "ended",
        "PreToolUse": "running_tool", "PostToolUse": "processing", "Stop": "waiting_for_input",
    ]
    /// Codex transcript parser events (ConversationParser).
    private let codexTranscript: [(NormalizedAgentEvent, String)] = [
        (.preToolUse, "running_tool"), (.permissionRequest, "waiting_for_input"), (.postToolUse, "processing"),
    ]

    private func oldIsBusy(_ status: String) -> Bool { status != "waiting_for_input" && status != "ended" }

    func testMarksBusyAgreesWithEveryProvidersOldStatusMap() throws {
        let providers: [(String, [String: String], (String) -> NormalizedAgentEvent?)] = [
            ("claude", claudeMap, NormalizedAgentEvent.claudeEvent(named:)),
            ("codex", codexMap, NormalizedAgentEvent.codexEvent(named:)),
            ("devin", devinMap, NormalizedAgentEvent.devinEvent(named:)),
        ]
        for (name, map, resolve) in providers {
            for (raw, status) in map {
                let event = try XCTUnwrap(resolve(raw), "\(name) \(raw)")
                XCTAssertEqual(event.marksBusy, oldIsBusy(status), "\(name) \(raw)")
            }
        }
        for (event, status) in codexTranscript {
            XCTAssertEqual(event.marksBusy, oldIsBusy(status), "codex transcript \(event)")
        }
    }

    func testEnvelopeDecodesWithAndWithoutStatus() throws {
        for status in [#","status":"processing""#, ""] {
            let json = #"{"session_id":"s","cwd":"/tmp","event":"Stop"\#(status)}"#
            let envelope = try JSONDecoder().decode(AgentHookEnvelope.self, from: Data(json.utf8))
            XCTAssertEqual(envelope.event, "Stop")
        }
    }
}
