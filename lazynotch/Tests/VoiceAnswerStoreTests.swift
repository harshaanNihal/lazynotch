import XCTest
@testable import lazynotch

/// What a spoken answer can and cannot reach, on the real store and broker.
@MainActor
final class VoiceAnswerStoreTests: XCTestCase {
    private let store = SessionStore.shared
    private var created: [ProviderSessionKey] = []

    override func tearDown() async throws {
        // The store is shared: a session left here shows up in any roster test later in this process.
        for key in created {
            store.cancelPendingQuestion(in: key)
            store.dismissSession(key)
            XCTAssertNil(store.sessions[key])
        }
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

    // MARK: - Which question

    private func questions(_ sessions: [SessionData], open: CardVoice.Card? = nil, panel: Bool = false) -> VoiceQuestions {
        VoiceQuestions(all: sessions, fleet: sessions, openCard: open, isPanelOpen: panel, name: { $0.rawSessionId })
    }

    private func isQuestion(_ choice: VoiceQuestionChoice, _ card: Card) -> Bool {
        if case .question(let question) = choice { question.requestId == card.requestId && question.key == card.key } else { false }
    }

    private func isRefused(_ choice: VoiceQuestionChoice) -> Bool {
        if case .refused = choice { true } else { false }
    }

    private func onScreen(_ card: Card) -> CardVoice.Card {
        CardVoice.Card(sessionKey: card.key, requestId: card.requestId)
    }

    func testWhichQuestionIsAnswered() async {
        let one = await card()
        let two = await card()
        let permission = await card(.permissionRequest, tool: "Bash")
        let many = await card(questions: ["Which path?", "Which colour?"])

        // Panel closed: the only one asking; a waiting permission is not asking.
        XCTAssertTrue(isQuestion(questions([permission.session, one.session]).choose(), one))
        XCTAssertTrue(isRefused(questions([one.session, two.session]).choose()))
        XCTAssertEqual(questions([permission.session]).choose(), .none)
        XCTAssertEqual(questions([]).choose(), .none)
        XCTAssertTrue(isRefused(questions([many.session]).choose()))

        // Panel open: the card on screen, and nothing unseen.
        let all = [one.session, two.session, permission.session, many.session]
        XCTAssertTrue(isQuestion(questions(all, open: onScreen(two), panel: true).choose(), two))
        XCTAssertEqual(questions([one.session], panel: true).choose(), .none)
        XCTAssertTrue(isRefused(questions(all, open: onScreen(permission), panel: true).choose()))
        XCTAssertTrue(isRefused(questions(all, open: onScreen(many), panel: true).choose()))
        let readOnly = CardVoice.Card(sessionKey: one.key, requestId: nil)
        XCTAssertTrue(isRefused(questions(all, open: readOnly, panel: true).choose()))
        let stale = CardVoice.Card(sessionKey: one.key, requestId: "an-earlier-request")
        XCTAssertTrue(isRefused(questions(all, open: stale, panel: true).choose()))

        store.expireInteractionRequest(two.requestId)
        XCTAssertTrue(isRefused(questions(all, open: onScreen(two), panel: true).choose()))
        XCTAssertFalse(questions(all).isStillAsked(VoiceQuestion(
            key: two.key, requestId: two.requestId, name: "two", question: "Which path?", options: []
        )))
        XCTAssertNil(two.session.pendingQuestionResponseContext)
    }

    func testAPermissionCardIsRefusedBeforeListeningAndNothingReachesTheHook() async {
        let permission = await card(.permissionRequest, tool: "Bash")
        for panel in [true, false] {
            let choice = questions([permission.session], open: onScreen(permission), panel: panel).choose()
            if case .question = choice { XCTFail("a permission request must never be a question") }
        }
        await assertNothingSent(permission)
    }

    func testAHiddenAgentIsNeitherAnsweredNorCounted() async {
        let shown = await card()
        let folded = await card()
        var closed = questions([shown.session, folded.session])
        closed.fleet = [shown.session]
        XCTAssertTrue(isQuestion(closed.choose(), shown))
        closed.fleet = []
        XCTAssertEqual(closed.choose(), .none)
    }

    // MARK: - The voice store, on the real chooser and store

    /// A rig whose question comes from the real chooser, with this card open, and whose answer goes to the real store.
    private func rig(open card: Card) -> VoiceRig {
        let rig = VoiceRig()
        rig.chooser = { [self] in questions([card.session], open: onScreen(card), panel: true).choose() }
        rig.answerer = { [store] in store.answerQuestionByVoice(sessionKey: $0.key, requestId: $0.requestId, text: $1) }
        return rig
    }

    func testWhileNamesAreHiddenRightCommandNeverListensButDictationDoes() async {
        let rig = rig(open: await card())
        rig.namesHidden = true
        rig.store.hold(.command)
        XCTAssertTrue(rig.listeners.isEmpty)
        XCTAssertNil(rig.store.question)
        XCTAssertNil(rig.store.agent)
        XCTAssertEqual(rig.agentLookups, 0)
        rig.store.hold(.option)
        XCTAssertEqual(rig.listeners.count, 1)
    }

    func testHoldingRightCommandOnAPermissionCardNeverListens() async {
        let permission = await card(.permissionRequest, tool: "Bash")
        for words in ["1", "yes", "allow"] {
            let rig = rig(open: permission)
            rig.next.final = words
            rig.store.hold(.command)
            rig.store.release()
            XCTAssertTrue(rig.listeners.isEmpty, words)
            XCTAssertEqual(rig.sends, [], words)
            XCTAssertEqual(rig.pastes, 0, words)
        }
        await assertNothingSent(permission)
    }

    func testAPermissionArrivingDuringTheCountdownGetsNothing() async {
        for words in ["1", "yes", "allow"] {
            let id = "voice-answer-\(UUID().uuidString)"
            let asked = await card(sessionId: id)
            let rig = rig(open: asked)
            rig.next.final = words
            rig.store.hold(.command)
            await rig.wait { rig.isListening }
            rig.store.release()
            await rig.wait { rig.clock.isWaiting(VoiceStore.countdown) }
            let permission = await card(.permissionRequest, tool: "Bash", sessionId: id)
            rig.clock.fire(VoiceStore.countdown)
            await rig.wait { if case .message = rig.store.state { true } else { false } }
            XCTAssertEqual(rig.pasted, words)
            XCTAssertEqual(rig.sends, [], words)
            XCTAssertEqual(rig.pastes, 0, words)
            XCTAssertEqual(permission.session.pendingQuestionResponseContext?.requestId, permission.requestId)
            await assertNothingSent(permission)
            rig.pasteboard.releaseGlobally()
        }
    }

    func testTheCardDrawsOnlyWhileThereAreWordsOnTheWay() {
        let question = VoiceQuestion(key: ProviderSessionKey(provider: .claude, rawSessionId: "q"), requestId: "r", name: "q", question: "?", options: [])
        let now = Date()
        XCTAssertEqual(VoiceQuestions.cardAnswer(question, .starting)?.phase, .listening(level: 0))
        XCTAssertEqual(VoiceQuestions.cardAnswer(question, .sending(text: "a", until: nil))?.phase, .waitingForReturn)
        XCTAssertEqual(VoiceQuestions.cardAnswer(question, .sending(text: "a", until: now))?.words, "a")
        for state: VoiceState in [.idle, .message("no"), .sent("q"), .done] {
            XCTAssertNil(VoiceQuestions.cardAnswer(question, state))
        }
        XCTAssertNil(VoiceQuestions.cardAnswer(nil, .starting))
    }

    func testAReplacedCardLeavingDoesNotClearTheNewOne() {
        let voice = CardVoice()
        let key = ProviderSessionKey(provider: .claude, rawSessionId: "q")
        let old = CardVoice.Card(sessionKey: key, requestId: "1")
        let new = CardVoice.Card(sessionKey: key, requestId: "2")
        voice.appeared(old)
        voice.appeared(new)
        voice.disappeared(old)
        XCTAssertEqual(voice.openCard, new)
        voice.disappeared(new)
        XCTAssertNil(voice.openCard)
    }
}
