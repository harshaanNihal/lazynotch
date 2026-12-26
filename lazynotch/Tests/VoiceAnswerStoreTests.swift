import XCTest
@testable import lazynotch

/// What a spoken answer can and cannot reach, on the real store and broker.
@MainActor
final class VoiceAnswerStoreTests: XCTestCase {
    private let store = SessionStore.shared
    private var created: [ProviderSessionKey] = []

    override func tearDown() async throws {
        created.forEach { store.cancelPendingQuestion(in: $0) }
        created = []
    }

    private struct Card {
        let session: SessionData
        let requestId: String
        let response: Task<Data?, Never>
        var key: ProviderSessionKey { session.sessionKey }
    }

    private func card(
        _ event: NormalizedAgentEvent = .preToolUse, tool: String = "AskUserQuestion", questions: [String] = ["Which path?"],
        sessionId: String = "voice-answer-\(UUID().uuidString)"
    ) async -> Card {
        let requestId = HookInteractionRequest.id(
            provider: .claude, rawSessionId: sessionId, hookEventName: event.rawValue, toolUseId: "tool-\(UUID().uuidString)"
        )
        let input: [String: AnyCodable] = tool == "AskUserQuestion"
            ? ["questions": AnyCodable(questions.map { ["question": $0, "options": [["label": "Yes"], ["label": "No"]]] })]
            : ["command": AnyCodable("rm -rf build")]
        HookInteractionResponseBroker.shared.registerRequest(requestId)
        let response = Task.detached { HookInteractionResponseBroker.shared.waitForResponse(requestId: requestId, timeout: 2) }
        let session = store.process(hookObservation(
            provider: .claude, rawSessionId: sessionId, transcriptPath: "/tmp/\(sessionId).jsonl", cwd: "/tmp/project",
            event: event, tool: tool, toolInput: input, interactive: true, interactionRequestId: requestId
        ))
        created.append(session.sessionKey)
        for _ in 0..<500 where !HookInteractionResponseBroker.shared.isWaitingForResponse(requestId: requestId) {
            try? await Task.sleep(for: .milliseconds(10))
        }
        return Card(session: session, requestId: requestId, response: response)
    }

    private func answer(_ card: Card, _ text: String, requestId: String? = nil) -> Bool {
        store.answerQuestionByVoice(sessionKey: card.key, requestId: requestId ?? card.requestId, text: text)
    }

    /// Nothing reached the hook: its wait is still open, and releasing it yields no response.
    private func assertNothingSent(_ card: Card, file: StaticString = #filePath, line: UInt = #line) async {
        XCTAssertTrue(HookInteractionResponseBroker.shared.isWaitingForResponse(requestId: card.requestId), file: file, line: line)
        HookInteractionResponseBroker.shared.abandonWait(requestId: card.requestId)
        let data = await card.response.value
        XCTAssertNil(data, file: file, line: line)
    }

    func testAPermissionCardCanNeverBeAnsweredByVoice() async {
        let card = await card(.permissionRequest, tool: "Bash")
        XCTAssertEqual(card.session.pendingQuestionResponseContext?.kind, .permissionRequest, "precondition")
        for words in ["1", "yes", "allow", "Yes", "Allow once"] {
            XCTAssertFalse(answer(card, words), words)
        }
        XCTAssertEqual(card.session.pendingQuestionResponseContext?.requestId, card.requestId)
        await assertNothingSent(card)
    }

    func testTheWordsAreTheAnswerAndNeverAnOption() async throws {
        let card = await card()
        XCTAssertTrue(answer(card, "2"))
        let data = await card.response.value
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: try XCTUnwrap(data)) as? [String: Any])
        let output = try XCTUnwrap(json["hookSpecificOutput"] as? [String: Any])
        let input = try XCTUnwrap(output["updatedInput"] as? [String: Any])
        XCTAssertEqual(input["answers"] as? [String: String], ["Which path?": "2"])
        XCTAssertTrue(card.session.pendingQuestions.isEmpty)
        XCTAssertFalse(answer(card, "2"), "answered already")
    }

    func testAChangedRequestSendsNothing() async {
        let card = await card()
        XCTAssertFalse(answer(card, "yes", requestId: "an-earlier-request"))
        await assertNothingSent(card)
    }

    func testAPermissionThatReplacedTheQuestionSendsNothing() async {
        let id = "voice-answer-\(UUID().uuidString)"
        let asked = await card(sessionId: id)
        let permission = await card(.permissionRequest, tool: "Bash", sessionId: id)
        XCTAssertEqual(permission.session.pendingQuestionResponseContext?.kind, .permissionRequest, "precondition")
        XCTAssertFalse(answer(asked, "1"))
        // Even with the new request's own id.
        XCTAssertFalse(answer(permission, "1"))
        await assertNothingSent(permission)
    }

    func testAnExpiredCardSendsNothing() async {
        let card = await card()
        store.expireInteractionRequest(card.requestId)
        XCTAssertFalse(answer(card, "yes"))
        HookInteractionResponseBroker.shared.abandonWait(requestId: card.requestId)
        let data = await card.response.value
        XCTAssertNil(data)
    }

    func testSeveralQuestionsOrNoWordsSendNothing() async {
        let two = await card(questions: ["Which path?", "Which colour?"])
        XCTAssertFalse(answer(two, "yes"))
        await assertNothingSent(two)
        let one = await card()
        XCTAssertFalse(answer(one, "  "))
        await assertNothingSent(one)
    }
}
