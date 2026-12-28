import AVFoundation
import XCTest
import IOKit.hidsystem
@testable import lazynotch

/// Sleeps that end only when a test says so.
@MainActor
final class FakeClock {
    private var waiting: [(Duration, AsyncStream<Void>.Continuation)] = []

    func sleep(_ duration: Duration) async throws {
        let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
        waiting.append((duration, continuation))
        for await _ in stream { return }
        throw CancellationError()
    }

    func isWaiting(_ duration: Duration) -> Bool { waiting.contains { $0.0 == duration } }

    func fire(_ duration: Duration) {
        let due = waiting.filter { $0.0 == duration }
        waiting.removeAll { $0.0 == duration }
        due.forEach { $0.1.yield() }
    }
}

@MainActor
final class FakeListener: VoiceListening {
    var holdsStart = false
    var hangsOnFinish = false
    var final = "hello there"
    private(set) var isCancelled = false
    private(set) var isStarted = false
    private var startGate: CheckedContinuation<Void, Never>?
    private var finishGate: CheckedContinuation<Void, Never>?
    private var onText: (String) -> Void = { _ in }
    private var onFailure: () -> Void = {}

    func start(
        onText: @escaping (String) -> Void,
        onLevel: @escaping @MainActor (Float) -> Void,
        onFailure: @escaping () -> Void
    ) async throws {
        self.onText = onText
        self.onFailure = onFailure
        if holdsStart { await withCheckedContinuation { startGate = $0 } }
        isStarted = true
    }

    func finishStarting() { startGate?.resume(); startGate = nil }
    func say(_ text: String) { onText(text) }
    func breakDown() { onFailure() }

    func finish() async -> String {
        if hangsOnFinish { await withCheckedContinuation { finishGate = $0 } }
        return final
    }

    func cancel() {
        isCancelled = true
        finishGate?.resume()
        finishGate = nil
    }
}

/// The closures keep the rig alive on purpose: work a test cancels can still resume after the test is over.
@MainActor
final class VoiceRig {
    let clock = FakeClock()
    var listeners: [FakeListener] = []
    var next = FakeListener()
    let pasteboard = NSPasteboard(name: .init("com.lazynotch.app.tests.voice.\(UUID().uuidString)"))
    var pastes = 0
    var tidyCalls = 0
    var tidyOn = false
    var tidyReply: String?
    var tidyHangs = false
    var secure = false
    var front: pid_t = 1
    var keyIsDown = true
    var missing: String?
    var escapeHeld = false
    var talkOn = true
    var choice = VoiceAgentChoice.agent(VoiceRig.claude)
    /// What a later look at the agent finds; nil means nothing changed.
    var later: VoiceAgentChoice?
    var sends: [String] = []
    var sendResult = VoiceSendResult.sent
    var sendHangs = false
    /// What the store told Control the Mac.
    var control: [String] = []
    var isAsking = false
    var sinceOtherInput: TimeInterval = .infinity
    var time = Date(timeIntervalSince1970: 1_000_000)
    var asked = VoiceQuestionChoice.none
    var namesHidden = false
    /// The real chooser and store, in place of the fakes above.
    var chooser: (() -> VoiceQuestionChoice)?
    var answerer: ((VoiceQuestion, String) -> Bool)?
    var stillAsked = true
    var answers: [String] = []
    var answerIsTaken = true
    var sendsByItself = true
    var returnHeld = false
    var agentLookups = 0

    static let claude = VoiceAgent(
        key: ProviderSessionKey(provider: .claude, rawSessionId: "a"), name: "notchi", isFinished: false,
        target: .tmux(socket: "/tmp/s", pane: "%1"), processId: 42, processStartedAt: 7
    )
    private(set) var store: VoiceStore!

    static var pasteboards: [NSPasteboard] = []

    init() {
        Self.pasteboards.append(pasteboard)
        let inserter = VoiceInserter(
            pasteboard: pasteboard,
            sendPaste: { [self] in pastes += 1 },
            sleep: { [clock] in try await clock.sleep($0) }
        )
        store = VoiceStore(.init(
            listener: { [self] in
                listeners.append(next)
                return next
            },
            inserter: inserter,
            tidy: { [self, clock] _ in
                tidyCalls += 1
                let reply = tidyReply
                if tidyHangs { try? await clock.sleep(.seconds(999)) }
                return reply
            },
            tidyIsOn: { [self] in tidyOn },
            missingPermission: { [self] in missing },
            isSecureInput: { [self] in secure },
            frontApp: { [self] in front },
            isKeyDown: { [self] _ in keyIsDown },
            talkIsOn: { [self] in talkOn },
            chooseAgent: { [self] in
                agentLookups += 1
                return choice
            },
            checkAgent: { [self] _ in later ?? choice },
            send: { [self] text, _, stillThere in
                guard stillThere() != nil else { return .notAttempted }
                sends.append(text)
                while sendHangs { await Task.yield() }
                return sendResult
            },
            secondsSinceOtherInput: { [self] in sinceOtherInput },
            now: { [self] in time },
            setEscape: { [self] in escapeHeld = $0 },
            sleep: { [clock] in try await clock.sleep($0) },
            present: { _ in },
            control: .init(
                isOn: { true },
                isAsking: { [self] in isAsking },
                begin: { [self] in control.append("begin") },
                finish: { [self] in control.append("finish \($0)") },
                drop: { [self] in control.append("drop") },
                stop: { [self] in control.append("stop") },
                keys: { [self] in control.append($0 ? "down" : "up") }
            ),
            sendsByItself: { [self] in sendsByItself },
            setReturn: { [self] in returnHeld = $0 },
            namesAreHidden: { [self] in namesHidden },
            chooseQuestion: { [self] in chooser?() ?? asked },
            isStillAsked: { [self] _ in stillAsked },
            answer: { [self] question, text in
                answers.append(text)
                return answerer?(question, text) ?? answerIsTaken
            }
        ))
    }

    var pasted: String? { pasteboard.string(forType: .string) }

    var isListening: Bool {
        if case .listening = store.state { true } else { false }
    }

    func wait(for condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async {
        for _ in 0..<1000 {
            if condition() { return }
            await Task.yield()
        }
        XCTFail("Timed out in state \(store.state)", file: file, line: line)
    }

    func speak() async {
        store.hold()
        await wait { isListening }
    }

    /// Speak and let go, up to wherever it ends.
    func dictate(_ words: String) async {
        next.final = words
        await speak()
        store.release()
        await wait { if case .finishing = store.state { false } else { true } }
    }
}

@MainActor
final class VoiceExtensionTests: XCTestCase {
    private let rightOption = NSEvent.ModifierFlags.option.rawValue | UInt(NX_DEVICERALTKEYMASK)
    private let leftOption = NSEvent.ModifierFlags.option.rawValue | UInt(NX_DEVICELALTKEYMASK)

    override func tearDown() async throws {
        VoiceRig.pasteboards.forEach { $0.releaseGlobally() }
        VoiceRig.pasteboards = []
    }

    // MARK: - Answer by voice

    private static let question = VoiceQuestion(
        key: ProviderSessionKey(provider: .claude, rawSessionId: "q"), requestId: "r1", name: "sorter",
        question: "Which path?", options: ["Fast", "Careful"]
    )

    /// Holds right ⌘ on a question, says `words` and lets go, up to the countdown or the wait for Return.
    private func answering(_ words: String, _ rig: VoiceRig) async {
        rig.asked = .question(Self.question)
        rig.next.final = words
        rig.store.hold(.command)
        await rig.wait { rig.isListening }
        rig.store.release()
        await rig.wait { if case .sending = rig.store.state { true } else { false } }
    }

    private func assertNothingTypedOrSent(_ rig: VoiceRig, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(rig.agentLookups, 0, file: file, line: line)
        XCTAssertEqual(rig.sends, [], file: file, line: line)
        XCTAssertEqual(rig.pastes, 0, file: file, line: line)
        XCTAssertEqual(rig.tidyCalls, 0, file: file, line: line)
    }

    func testAnAnswerGoesWordForWordToItsCardAndNowhereElse() async {
        let rig = VoiceRig()
        rig.tidyOn = true
        await answering("um the second one please", rig)
        XCTAssertEqual(rig.store.question, Self.question)
        XCTAssertEqual(rig.answers, [])
        await rig.wait { rig.clock.isWaiting(VoiceStore.countdown) }
        rig.clock.fire(VoiceStore.countdown)
        await rig.wait { rig.store.state == .sent("sorter") }
        XCTAssertEqual(rig.answers, ["um the second one please"])
        assertNothingTypedOrSent(rig)
    }

    func testEscDuringTheCountdownSendsNoAnswer() async {
        let rig = VoiceRig()
        await answering("yes", rig)
        rig.store.cancelInProgress()
        rig.clock.fire(VoiceStore.countdown)
        for _ in 0..<50 { await Task.yield() }
        XCTAssertEqual(rig.answers, [])
        XCTAssertNil(rig.store.question)
        XCTAssertFalse(rig.escapeHeld)
    }

    func testARefusedQuestionNeverListensOrFallsBackToAMessage() {
        let rig = VoiceRig()
        rig.asked = .refused("Answer this one with a click")
        rig.store.hold(.command)
        XCTAssertEqual(rig.store.state, .message("Answer this one with a click"))
        XCTAssertTrue(rig.listeners.isEmpty)
        assertNothingTypedOrSent(rig)
    }

    func testAnAnswerTheStoreRefusesIsCopiedAndSaidSo() async {
        let rig = VoiceRig()
        rig.answerIsTaken = false
        await answering("yes", rig)
        await rig.wait { rig.clock.isWaiting(VoiceStore.countdown) }
        rig.clock.fire(VoiceStore.countdown)
        await rig.wait { if case .message = rig.store.state { true } else { false } }
        XCTAssertEqual(rig.pasted, "yes")
        assertNothingTypedOrSent(rig)
    }

    func testAtTheTimeLimitAnAnswerIsOnlyCopied() async {
        let rig = VoiceRig()
        rig.asked = .question(Self.question)
        rig.store.hold(.command)
        await rig.wait { rig.isListening && rig.clock.isWaiting(VoiceStore.maximumLength) }
        rig.clock.fire(VoiceStore.maximumLength)
        await rig.wait { if case .message = rig.store.state { true } else { false } }
        XCTAssertEqual(rig.pasted, "hello there")
        XCTAssertEqual(rig.answers, [])
        assertNothingTypedOrSent(rig)
    }

    func testASecondKeyDropsTheQuestion() async {
        let rig = VoiceRig()
        rig.asked = .question(Self.question)
        rig.store.hold(.command)
        await rig.wait { rig.isListening }
        rig.store.handleControl(.start)
        XCTAssertNil(rig.store.question)
    }

    func testWithoutSendingByItselfReturnSendsOnce() async {
        let rig = VoiceRig()
        rig.sendsByItself = false
        await answering("yes", rig)
        XCTAssertEqual(rig.store.state, .sending(text: "yes", until: nil))
        XCTAssertTrue(rig.returnHeld)
        XCTAssertFalse(rig.clock.isWaiting(VoiceStore.countdown))
        rig.store.confirm()
        rig.store.confirm()
        await rig.wait { rig.store.state == .sent("sorter") }
        XCTAssertEqual(rig.answers, ["yes"])
        XCTAssertFalse(rig.returnHeld)
    }

    func testReturnAlsoSendsAMessage() async {
        let rig = VoiceRig()
        rig.sendsByItself = false
        rig.next.final = "run the tests"
        rig.store.hold(.command)
        await rig.wait { rig.isListening }
        rig.store.release()
        await rig.wait { rig.returnHeld }
        XCTAssertEqual(rig.sends, [])
        rig.store.confirm()
        await rig.wait { rig.store.state == .sent("notchi") }
        XCTAssertEqual(rig.sends, ["run the tests"])
    }

    func testWaitingForReturnGivesTheKeyBackWhenTheQuestionGoesOrTimeRunsOut() async {
        for goes in [true, false] {
            let rig = VoiceRig()
            rig.sendsByItself = false
            await answering("yes", rig)
            let wait = goes ? VoiceStore.keyPoll : VoiceStore.returnLimit
            rig.stillAsked = !goes
            // Fired until it lands: the hold's own key poll may still be asleep on the same duration.
            await rig.wait {
                if case .message = rig.store.state { return true }
                rig.clock.fire(wait)
                return false
            }
            XCTAssertFalse(rig.returnHeld)
            XCTAssertEqual(rig.pasted, "yes")
            rig.store.confirm()
            XCTAssertEqual(rig.answers, [])
        }
    }

    func testWordsAreNotSentOnceNamesAreHidden() async {
        for answers in [true, false] {
            let rig = VoiceRig()
            if answers { await answering("yes", rig) } else { await countDown(rig, "yes") }
            await rig.wait { rig.clock.isWaiting(VoiceStore.countdown) }
            rig.namesHidden = true
            rig.clock.fire(VoiceStore.countdown)
            await rig.wait { if case .message = rig.store.state { true } else { false } }
            XCTAssertEqual(rig.pasted, "yes")
            XCTAssertEqual(rig.answers, [])
            XCTAssertEqual(rig.sends, [])
            XCTAssertFalse(rig.escapeHeld)
        }
    }

    func testTheBandNamesNobodyWhileNamesAreHidden() async {
        let rig = VoiceRig()
        await answering("yes", rig)
        XCTAssertEqual(rig.store.shownQuestion, Self.question)
        rig.namesHidden = true
        XCTAssertNil(rig.store.shownQuestion)
        XCTAssertNil(rig.store.shownAgent)

        let other = VoiceRig()
        await countDown(other)
        XCTAssertEqual(other.store.shownAgent, VoiceRig.claude)
        other.namesHidden = true
        XCTAssertNil(other.store.shownAgent)
    }

    /// Hidden names, or "Talk to agents" switched off: Return goes back without waiting for a press or the limit.
    func testReturnIsReleasedAtOnceWhenTheWordsCanNoLongerBeSent() async {
        for switchOff in [true, false] {
            let rig = VoiceRig()
            rig.sendsByItself = false
            await answering("yes", rig)
            XCTAssertTrue(rig.returnHeld)
            if switchOff { rig.talkOn = false } else { rig.namesHidden = true }
            await rig.wait {
                if case .message = rig.store.state { return true }
                rig.clock.fire(VoiceStore.keyPoll)
                return false
            }
            XCTAssertFalse(rig.returnHeld)
            XCTAssertEqual(rig.pasted, "yes")
            rig.store.confirm()
            XCTAssertEqual(rig.answers, [])
        }
    }

    func testReturnIsNeverTakenWhileNamesAreHidden() async {
        let rig = VoiceRig()
        rig.sendsByItself = false
        rig.asked = .question(Self.question)
        rig.next.final = "yes"
        rig.store.hold(.command)
        await rig.wait { rig.isListening }
        rig.namesHidden = true
        rig.store.release()
        await rig.wait { if case .message = rig.store.state { true } else { false } }
        XCTAssertFalse(rig.returnHeld)
        XCTAssertEqual(rig.pasted, "yes")
    }

    func testAnUncertainSendNamesNoAgentWhileHidden() async {
        let rig = VoiceRig()
        rig.sendHangs = true
        rig.sendResult = .uncertain
        await countDown(rig)
        rig.clock.fire(VoiceStore.countdown)
        await rig.wait { rig.sends.count == 1 }
        rig.namesHidden = true
        rig.sendHangs = false
        await rig.wait { rig.store.state == .message("Check the agent. Copied.") }
    }

    // MARK: - Control the Mac

    private func controlled(_ rig: VoiceRig) -> [String] { rig.control.filter { !["drop", "down", "up"].contains($0) } }

    func testBothKeysMakeAJobThatIsNeverPastedAndEscIsHeldOnlyAfterLettingGo() async {
        let rig = VoiceRig()
        rig.next.final = "add milk"
        rig.store.handleControl(.arm)
        rig.store.handleControl(.start)
        await rig.wait { rig.isListening }
        XCTAssertTrue(rig.store.isControlling)
        XCTAssertFalse(rig.escapeHeld, "Option-Command-Esc is Force Quit")
        rig.store.handleControl(.finish)
        XCTAssertTrue(rig.escapeHeld)
        await rig.wait { rig.control.contains("finish add milk") }
        XCTAssertEqual(rig.pastes, 0)
        XCTAssertEqual(controlled(rig), ["begin", "finish add milk"])
    }

    func testALateSecondKeySwitchesTheDictationAndKeepsItsWords() async {
        for first in VoiceKey.allCases {
            let rig = VoiceRig()
            rig.next.final = "move it"
            rig.store.hold(first)
            await rig.wait { rig.isListening }
            rig.store.handleControl(.start)
            XCTAssertNil(rig.store.agent)
            XCTAssertFalse(rig.escapeHeld)
            XCTAssertEqual(rig.listeners.count, 1)
            rig.store.handleControl(.finish)
            await rig.wait { rig.control.contains("finish move it") }
            XCTAssertEqual(rig.pastes, 0)
            XCTAssertTrue(rig.sends.isEmpty)
        }
    }

    func testWithACardUpTheTwoKeysAreItsAnswerNotANewJob() {
        let rig = VoiceRig()
        rig.isAsking = true
        rig.store.handleControl(.arm)
        rig.store.handleControl(.start)
        rig.store.handleControl(.finish)
        XCTAssertEqual(rig.control, ["down", "up"])
        XCTAssertEqual(rig.listeners.count, 0)
    }

    func testEscAndAPlainDictationBothReachARunningJob() async {
        let rig = VoiceRig()
        rig.store.cancelInProgress()
        XCTAssertEqual(rig.control, ["stop"])
        await rig.speak()
        XCTAssertTrue(rig.control.contains("drop"))
        XCTAssertFalse(rig.store.isControlling)
    }

    // MARK: - Switch

    func testOffBuildsNothing() {
        let before = VoiceStore.isCreated
        Extensions.feature(.voice)?.deactivate()
        Extensions.handleEscapeHotKey()
        Extensions.handleEscapeHotKey(id: VoiceEscapeKey.returnID)
        XCTAssertEqual(VoiceStore.isCreated, before)
    }

    // MARK: - Key

    func testHoldStartsAndReleaseFinishes() {
        var key = VoiceKeyDetector()
        XCTAssertEqual(key.flagsChanged(keyCode: 61, flags: rightOption), .arm)
        XCTAssertEqual(key.holdElapsed(), .start)
        XCTAssertEqual(key.flagsChanged(keyCode: 61, flags: 0), .finish)
    }

    func testATapDoesNothing() {
        var key = VoiceKeyDetector()
        _ = key.flagsChanged(keyCode: 61, flags: rightOption)
        XCTAssertEqual(key.flagsChanged(keyCode: 61, flags: 0), .cancel)
        XCTAssertNil(key.holdElapsed())
    }

    func testLeftOptionNeverStarts() {
        var key = VoiceKeyDetector()
        XCTAssertNil(key.flagsChanged(keyCode: 58, flags: leftOption))
        XCTAssertNil(key.holdElapsed())
        XCTAssertNil(key.flagsChanged(keyCode: 61, flags: rightOption | leftOption))
        XCTAssertNil(key.holdElapsed())
    }

    func testAnOrdinaryKeyOrAnotherModifierCancels() {
        var key = VoiceKeyDetector()
        _ = key.flagsChanged(keyCode: 61, flags: rightOption)
        XCTAssertEqual(key.keyPressed(), .cancel)
        XCTAssertNil(key.holdElapsed())
        XCTAssertNil(key.flagsChanged(keyCode: 61, flags: 0))

        _ = key.flagsChanged(keyCode: 61, flags: rightOption)
        _ = key.holdElapsed()
        XCTAssertEqual(key.flagsChanged(keyCode: 56, flags: rightOption | NSEvent.ModifierFlags.shift.rawValue), .cancel)
        XCTAssertNil(key.flagsChanged(keyCode: 61, flags: 0))
    }

    /// `.option` stays set while left ⌥ is down, so only the device bit says right ⌥ was let go.
    func testRightReleaseIsSeenWhileLeftOptionIsDown() {
        var key = VoiceKeyDetector()
        _ = key.flagsChanged(keyCode: 61, flags: rightOption)
        _ = key.holdElapsed()
        XCTAssertEqual(key.flagsChanged(keyCode: 61, flags: leftOption), .finish)
    }

    // MARK: - Dictation

    func testFinishPastesOnce() async {
        let rig = VoiceRig()
        await rig.dictate("hello there")
        XCTAssertEqual(rig.store.state, .done)
        XCTAssertEqual(rig.pastes, 1)
        XCTAssertEqual(rig.pasted, "hello there ")
        XCTAssertFalse(rig.escapeHeld)
        await rig.wait { rig.clock.isWaiting(VoiceStore.doneLingers) }
        rig.clock.fire(VoiceStore.doneLingers)
        await rig.wait { rig.store.state == .idle }
    }

    func testNewlinesAreNeverPasted() async {
        let rig = VoiceRig()
        await rig.dictate("rm this\nnow\n")
        XCTAssertEqual(rig.pasted, "rm this now ")
    }

    func testCancelPastesNothingAndReleasesTheMicrophone() async {
        let rig = VoiceRig()
        await rig.speak()
        XCTAssertTrue(rig.escapeHeld)
        rig.store.cancelInProgress()
        XCTAssertEqual(rig.store.state, .idle)
        XCTAssertTrue(rig.next.isCancelled)
        XCTAssertFalse(rig.escapeHeld)
        XCTAssertEqual(rig.pastes, 0)
    }

    func testEmptySpeechPastesNothing() async {
        let rig = VoiceRig()
        await rig.dictate("  ")
        XCTAssertEqual(rig.store.state, .idle)
        XCTAssertEqual(rig.pastes, 0)
    }

    func testReleaseWhileStartingTearsDown() async {
        let rig = VoiceRig()
        rig.next.holdsStart = true
        rig.store.hold()
        await rig.wait { rig.clock.isWaiting(VoiceStore.keyPoll) }
        rig.store.release()
        XCTAssertEqual(rig.store.state, .idle)
        rig.next.finishStarting()
        await rig.wait { rig.next.isStarted }
        XCTAssertTrue(rig.next.isCancelled)
        XCTAssertEqual(rig.store.state, .idle)
    }

    func testALostKeyUpCountsAsARelease() async {
        let rig = VoiceRig()
        await rig.speak()
        rig.keyIsDown = false
        await rig.wait { rig.clock.isWaiting(VoiceStore.keyPoll) }
        rig.clock.fire(VoiceStore.keyPoll)
        await rig.wait { rig.store.state == .done }
        XCTAssertEqual(rig.pastes, 1)
    }

    func testTwoMinutesCopiesInsteadOfPasting() async {
        let rig = VoiceRig()
        await rig.speak()
        await rig.wait { rig.clock.isWaiting(VoiceStore.maximumLength) }
        rig.clock.fire(VoiceStore.maximumLength)
        await rig.wait { if case .message = rig.store.state { true } else { false } }
        XCTAssertEqual(rig.pastes, 0)
        XCTAssertEqual(rig.pasted, "hello there")
    }

    func testAHoldDuringDoneStartsAtOnce() async {
        let rig = VoiceRig()
        await rig.dictate("first")
        XCTAssertEqual(rig.store.state, .done)
        rig.next = FakeListener()
        await rig.speak()
        XCTAssertEqual(rig.listeners.count, 2)
    }

    func testAHoldDuringAMessageStartsAtOnce() async {
        let rig = VoiceRig()
        rig.secure = true
        rig.store.hold()
        rig.secure = false
        await rig.speak()
    }

    func testAHoldWhileBusyIsIgnored() async {
        let rig = VoiceRig()
        await rig.speak()
        rig.store.hold()
        XCTAssertEqual(rig.listeners.count, 1)
    }

    func testAHungFinishFallsBackToTheWordsHeard() async {
        let rig = VoiceRig()
        rig.next.hangsOnFinish = true
        await rig.speak()
        rig.next.say("words so far")
        rig.store.release()
        await rig.wait { rig.clock.isWaiting(VoiceStore.finishLimit) }
        rig.clock.fire(VoiceStore.finishLimit)
        await rig.wait { rig.store.state == .done }
        XCTAssertEqual(rig.pasted, "words so far ")
        XCTAssertTrue(rig.next.isCancelled)
    }

    func testABrokenMicrophoneEndsWithAMessage() async {
        let rig = VoiceRig()
        await rig.speak()
        rig.next.breakDown()
        guard case .message = rig.store.state else { return XCTFail("\(rig.store.state)") }
        XCTAssertTrue(rig.next.isCancelled)
    }

    func testAnErrorAfterLettingGoKeepsTheWords() async {
        let rig = VoiceRig()
        await rig.speak()
        rig.store.release()
        rig.next.breakDown()
        await rig.wait { rig.store.state == .done }
        XCTAssertEqual(rig.pastes, 1)
    }

    func testAMissingPermissionOpensNoMicrophone() {
        let rig = VoiceRig()
        rig.missing = "Allow the microphone"
        rig.store.hold()
        XCTAssertEqual(rig.store.state, .message("Allow the microphone"))
        XCTAssertTrue(rig.listeners.isEmpty)
    }

    func testSecureTypingRefusesAtTheStartAndCopiesAtTheEnd() async {
        let rig = VoiceRig()
        rig.secure = true
        rig.store.hold()
        XCTAssertEqual(rig.store.state, .message(VoiceStore.secureMessage))
        XCTAssertTrue(rig.listeners.isEmpty)

        rig.secure = false
        await rig.speak()
        rig.secure = true
        rig.store.release()
        await rig.wait { if case .message = rig.store.state { true } else { false } }
        XCTAssertEqual(rig.pastes, 0)
        XCTAssertEqual(rig.pasted, "hello there")
    }

    func testAChangedFrontAppCopies() async {
        for switchesWhileSpeaking in [true, false] {
            let rig = VoiceRig()
            await rig.speak()
            if switchesWhileSpeaking { rig.front = 2 }
            rig.store.release()
            rig.front = 2
            await rig.wait { if case .message = rig.store.state { true } else { false } }
            XCTAssertEqual(rig.pastes, 0)
            XCTAssertEqual(rig.pasted, "hello there")
        }
    }

    // MARK: - Talk to agents

    private func countDown(_ rig: VoiceRig, _ words: String = "run the tests") async {
        rig.next.final = words
        rig.store.hold(.command)
        await rig.wait { rig.isListening }
        rig.store.release()
        await rig.wait { rig.clock.isWaiting(VoiceStore.countdown) }
    }

    private func finishCountDown(_ rig: VoiceRig) async {
        rig.clock.fire(VoiceStore.countdown)
        await rig.wait { if case .sending = rig.store.state { false } else if case .delivering = rig.store.state { false } else { true } }
    }

    func testRightCommandStartsLeftDoesNotAndCommandCCancels() {
        let right = NSEvent.ModifierFlags.command.rawValue | UInt(NX_DEVICERCMDKEYMASK)
        let left = NSEvent.ModifierFlags.command.rawValue | UInt(NX_DEVICELCMDKEYMASK)
        var key = VoiceKeyDetector(.command)
        XCTAssertNil(key.flagsChanged(keyCode: 55, flags: left))
        XCTAssertNil(key.holdElapsed())
        XCTAssertNil(key.flagsChanged(keyCode: 54, flags: right | rightOption))
        XCTAssertNil(key.holdElapsed())
        XCTAssertEqual(key.flagsChanged(keyCode: 54, flags: right), .arm)
        XCTAssertEqual(key.keyPressed(), .cancel)
        XCTAssertNil(key.holdElapsed())
        XCTAssertEqual(key.flagsChanged(keyCode: 54, flags: right), .arm)
        XCTAssertEqual(key.holdElapsed(), .start)
        XCTAssertEqual(key.flagsChanged(keyCode: 54, flags: 0), .finish)

        var option = VoiceKeyDetector()
        XCTAssertNil(option.flagsChanged(keyCode: 61, flags: rightOption | right))
        XCTAssertNil(option.holdElapsed())
    }

    func testTheSwitchOffIgnoresRightCommand() {
        let rig = VoiceRig()
        rig.talkOn = false
        rig.store.hold(.command)
        XCTAssertEqual(rig.store.state, .idle)
        XCTAssertTrue(rig.listeners.isEmpty)
    }

    func testNoTargetOpensNoMicrophone() {
        let rig = VoiceRig()
        rig.choice = .none("notchi is still working")
        rig.store.hold(.command)
        XCTAssertEqual(rig.store.state, .message("notchi is still working"))
        XCTAssertTrue(rig.listeners.isEmpty)
    }

    func testTheCountdownSendsExactlyOnceAndNeverPastesOrTidies() async {
        let rig = VoiceRig()
        rig.tidyOn = true
        await countDown(rig, "run the tests\nand fix them")
        XCTAssertTrue(rig.escapeHeld)
        XCTAssertEqual(rig.sends, [])
        rig.secure = true
        rig.front = 2
        await finishCountDown(rig)
        XCTAssertEqual(rig.store.state, .sent("notchi"))
        rig.clock.fire(VoiceStore.countdown)
        rig.store.release()
        XCTAssertEqual(rig.sends, ["run the tests and fix them"])
        XCTAssertEqual(rig.pastes, 0)
        XCTAssertEqual(rig.tidyCalls, 0)
        XCTAssertNil(rig.pasted)
        XCTAssertFalse(rig.escapeHeld)
    }

    func testEscapeInTheCountdownSendsNothing() async {
        let rig = VoiceRig()
        await countDown(rig)
        rig.store.cancelInProgress()
        XCTAssertEqual(rig.store.state, .idle)
        XCTAssertFalse(rig.escapeHeld)
        rig.clock.fire(VoiceStore.countdown)
        for _ in 0..<100 { await Task.yield() }
        XCTAssertEqual(rig.sends, [])
    }

    func testNothingStopsOrRepeatsASendUnderWay() async {
        let rig = VoiceRig()
        rig.sendHangs = true
        await countDown(rig)
        rig.clock.fire(VoiceStore.countdown)
        await rig.wait { rig.sends.count == 1 }
        XCTAssertFalse(rig.escapeHeld)
        rig.store.cancelInProgress()
        rig.store.hold(.command)
        rig.store.hold(.option)
        XCTAssertEqual(rig.store.state, .delivering(text: "run the tests"))
        rig.sendHangs = false
        await rig.wait { rig.store.state == .sent("notchi") }
        XCTAssertEqual(rig.sends.count, 1)
    }

    func testANewHoldDropsTheCountdown() async {
        let rig = VoiceRig()
        await countDown(rig)
        rig.next = FakeListener()
        await rig.speak()
        rig.clock.fire(VoiceStore.countdown)
        for _ in 0..<100 { await Task.yield() }
        XCTAssertEqual(rig.sends, [])
    }

    func testAnythingChangedByZeroSendsNothingAndCopies() async {
        let moved = VoiceAgent(
            key: VoiceRig.claude.key, name: "notchi", isFinished: false,
            target: .tmux(socket: "/tmp/s", pane: "%2"), processId: 42, processStartedAt: 7
        )
        for change in [{ (rig: VoiceRig) in rig.later = .none("waiting") }, { $0.later = .agent(moved) }, { $0.talkOn = false }] {
            let rig = VoiceRig()
            await countDown(rig)
            change(rig)
            await finishCountDown(rig)
            XCTAssertEqual(rig.sends, [])
            XCTAssertEqual(rig.pasted, "run the tests")
        }
    }

    func testAFailedSendCopiesAndIsNotRetried() async {
        for result in [VoiceSendResult.notAttempted, .uncertain, .denied] {
            let rig = VoiceRig()
            rig.sendResult = result
            await countDown(rig)
            await finishCountDown(rig)
            guard case .message = rig.store.state else { return XCTFail("\(rig.store.state)") }
            XCTAssertEqual(rig.sends.count, 1)
            XCTAssertEqual(rig.pasted, "run the tests")
            XCTAssertEqual(rig.pastes, 0)
        }
    }

    func testTwoMinutesCopiesAndNeverSends() async {
        let rig = VoiceRig()
        rig.store.hold(.command)
        await rig.wait { rig.isListening && rig.clock.isWaiting(VoiceStore.maximumLength) }
        rig.clock.fire(VoiceStore.maximumLength)
        await rig.wait { if case .message = rig.store.state { true } else { false } }
        XCTAssertEqual(rig.pasted, "hello there")
        XCTAssertEqual(rig.sends, [])
        XCTAssertFalse(rig.clock.isWaiting(VoiceStore.countdown))
    }

    /// ⌘Space or ⌘Tab may reach no monitor: the input clock and the front app say so, at the poll and at release.
    func testAnUnseenShortcutCancelsARightCommandHold() async {
        for (atRelease, change) in [true, false].flatMap({ atRelease in
            [{ (rig: VoiceRig) in rig.sinceOtherInput = 0.1 }, { $0.front = 2 }].map { (atRelease, $0) }
        }) {
            let rig = VoiceRig()
            rig.store.hold(.command)
            await rig.wait { rig.isListening && rig.clock.isWaiting(VoiceStore.keyPoll) }
            change(rig)
            if atRelease { rig.store.release() } else { rig.clock.fire(VoiceStore.keyPoll) }
            await rig.wait { rig.store.state == .idle }
            XCTAssertTrue(rig.next.isCancelled)
            XCTAssertEqual(rig.sends, [])
        }
    }

    func testTypingIgnoresOtherInput() async {
        let rig = VoiceRig()
        rig.sinceOtherInput = 0
        await rig.dictate("hello there")
        XCTAssertEqual(rig.pasted, "hello there ")
        XCTAssertEqual(rig.sends, [])
    }

    // MARK: - Tidy

    func testTidyOffNeverCallsClaude() async {
        let rig = VoiceRig()
        await rig.dictate("one two three four five")
        XCTAssertEqual(rig.tidyCalls, 0)
    }

    func testShortTextSkipsTidy() async {
        let rig = VoiceRig()
        rig.tidyOn = true
        await rig.dictate("yes please do")
        XCTAssertEqual(rig.tidyCalls, 0)
    }

    func testTidiedTextIsPasted() async {
        let rig = VoiceRig()
        rig.tidyOn = true
        rig.tidyReply = "Ship it on Friday."
        await rig.dictate("um ship it on friday")
        XCTAssertEqual(rig.pasted, "Ship it on Friday. ")
    }

    func testAFailedOrOversizedTidyPastesThePlainText() async {
        for reply in [nil, "", String(repeating: "long ", count: 40)] {
            let rig = VoiceRig()
            rig.tidyOn = true
            rig.tidyReply = reply
            await rig.dictate("ship it on friday")
            XCTAssertEqual(rig.tidyCalls, 1)
            XCTAssertEqual(rig.pasted, "ship it on friday ")
        }
    }

    func testASlowTidyPastesThePlainText() async {
        let rig = VoiceRig()
        rig.tidyOn = true
        rig.tidyHangs = true
        rig.next.final = "ship it on friday"
        await rig.speak()
        rig.store.release()
        await rig.wait { rig.clock.isWaiting(VoiceTidy.timeLimit) }
        rig.clock.fire(VoiceTidy.timeLimit)
        await rig.wait { rig.store.state == .done }
        XCTAssertEqual(rig.pasted, "ship it on friday ")
    }

    // MARK: - Pasteboard

    private func inserter(on pasteboard: NSPasteboard, clock: FakeClock) -> VoiceInserter {
        VoiceInserter(pasteboard: pasteboard, sendPaste: {}, sleep: { try await clock.sleep($0) })
    }

    private func fill(_ pasteboard: NSPasteboard) {
        let item = NSPasteboardItem()
        item.setString("kept", forType: .string)
        item.setData(Data("<b>kept</b>".utf8), forType: .html)
        let second = NSPasteboardItem()
        second.setString("also kept", forType: .string)
        pasteboard.clearContents()
        pasteboard.writeObjects([item, second])
    }

    private func restore(_ clock: FakeClock) async {
        for _ in 0..<100 { await Task.yield() }
        clock.fire(VoiceInserter.restoreDelay)
        for _ in 0..<100 { await Task.yield() }
    }

    func testThePasteIsMarkedAndTheOldContentsComeBack() async {
        let pasteboard = NSPasteboard(name: .init("com.lazynotch.app.tests.voice.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let clock = FakeClock()
        let inserter = inserter(on: pasteboard, clock: clock)
        fill(pasteboard)

        inserter.paste("dictated")
        XCTAssertEqual(pasteboard.string(forType: .string), "dictated")
        XCTAssertTrue(ClipboardHistory.isConcealed(types: (pasteboard.types ?? []).map(\.rawValue)))
        // A second paste before the restore must not save the first as the user's.
        inserter.paste("again")
        await restore(clock)

        XCTAssertEqual(pasteboard.pasteboardItems?.compactMap { $0.string(forType: .string) }, ["kept", "also kept"])
        XCTAssertEqual(pasteboard.pasteboardItems?.first?.data(forType: .html), Data("<b>kept</b>".utf8))
    }

    func testSomeoneElsesCopyIsNotOverwritten() async {
        let pasteboard = NSPasteboard(name: .init("com.lazynotch.app.tests.voice.\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let clock = FakeClock()
        let inserter = inserter(on: pasteboard, clock: clock)
        fill(pasteboard)

        inserter.paste("dictated")
        pasteboard.clearContents()
        pasteboard.setString("newer", forType: .string)
        await restore(clock)

        XCTAssertEqual(pasteboard.string(forType: .string), "newer")
    }

    func testAMicrophoneWithManyChannelsIsNotSilent() throws {
        let layout = try XCTUnwrap(AVAudioChannelLayout(layoutTag: kAudioChannelLayoutTag_DiscreteInOrder | 4))
        let natural = AVAudioFormat(standardFormatWithSampleRate: 48_000, channelLayout: layout)
        let speech = try XCTUnwrap(AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16_000, channels: 1, interleaved: true))
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: natural, frameCapacity: 4800))
        buffer.frameLength = 4800
        for index in 0..<4800 { buffer.floatChannelData?[0][index] = 0.5 * sinf(Float(index) * 0.06) }
        let converter = try XCTUnwrap(VoiceAudio.converter(from: natural, to: speech))
        let output = try XCTUnwrap(VoiceAudio.convert(buffer, with: converter, to: speech))
        let samples = try XCTUnwrap(output.int16ChannelData?[0])
        XCTAssertGreaterThan((0..<Int(output.frameLength)).map { samples[$0] }.max() ?? 0, 10_000)
    }

    func testTheCurrentLayoutHasAKeyForPaste() {
        XCTAssertLessThan(VoiceInserter.pasteKeyCode(), 128)
    }
}
