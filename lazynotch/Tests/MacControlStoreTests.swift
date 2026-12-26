import IOKit.hidsystem
import XCTest
@testable import lazynotch

/// An app made of values: what the job would do to a real one is only written down.
private final class FakeAccess: MacControlAccessing, @unchecked Sendable {
    var elements: [MacControlElement] = []
    var title = "Untitled"
    var dialogText: [String] = []
    var hitLimit = false
    /// Everything done to the app, in order.
    var done: [String] = []
    var reads = 0
    var touched = 0
    var windowIsFocused = true
    var focused: Int?
    var ignoresWrites = false
    var bodyFocused = true
    var onReplace: () -> Void = {}
    var bodySelects = true
    var onPress: (Int) -> Void = { _ in }
    var onType: (String) -> Void = { _ in }
    var typedChunks: [String] = []
    var typedTo: Set<pid_t> = []
    /// What typing does to the body; by default it lands at the end.
    var land: (String, String) -> String = { $0 + $1 }

    func index(_ id: Int) -> Int? { elements.firstIndex { $0.id == id } }
    func value(_ id: Int) -> String { index(id).map { elements[$0].value } ?? "" }

    func focusedWindow(of pid: pid_t) async -> Int? { touched += 1; return 100 }
    func isFocused(_ window: Int, of pid: pid_t) async -> Bool { windowIsFocused }
    func read(_ window: Int, isMail: Bool) async -> MacControlSnapshot? {
        reads += 1
        return MacControlSnapshot(title: title, elements: elements, dialogText: dialogText, hitLimit: hitLimit)
    }
    func element(_ id: Int, in window: Int) async -> MacControlElement? { index(id).map { elements[$0] } }
    func focusedElement(of pid: pid_t, in window: Int) async -> MacControlElement? {
        focused.flatMap(index).map { elements[$0] }
    }
    func press(_ id: Int) async -> Bool {
        done.append("press \(id)")
        onPress(id)
        return true
    }
    func replace(_ range: NSRange, of expected: String, with text: String, in id: Int) async -> String? {
        onReplace()
        guard value(id) == expected else { return nil }
        done.append("write \(id) \(range.location),\(range.length) \(text)")
        guard let index = index(id) else { return nil }
        if !ignoresWrites {
            elements[index].value = (elements[index].value as NSString).replacingCharacters(in: range, with: text)
        }
        return elements[index].value
    }
    func confirm(_ id: Int) async -> Bool {
        done.append("confirm \(id)")
        return true
    }
    func frame(of id: Int) async -> CGRect? { CGRect(x: id, y: 0, width: 1, height: 1) }
    var placed = CGRect.zero
    func windowFrame(_ window: Int) async -> CGRect? { placed }
    func focusBody(_ id: Int, atEnd: Bool) async -> Bool {
        done.append("cursor \(atEnd ? "end" : "top")")
        return bodySelects
    }
    func type(_ chunk: String, into id: Int, of pid: pid_t) async -> MacControlTyping {
        guard bodyFocused else { return .cursorElsewhere }
        typedChunks.append(chunk)
        typedTo.insert(pid)
        if let body = elements.firstIndex(where: \.isWebArea) { elements[body].value = land(elements[body].value, chunk) }
        onType(chunk)
        return .typed
    }
    func reset() async {}
}

private func button(_ id: Int, _ name: String, row: String = "", identifier: String = "", inDialog: Bool = false) -> MacControlElement {
    MacControlElement(id: id, role: "AXButton", name: name, identifier: identifier, rowText: row, inDialog: inDialog)
}

private func field(_ id: Int, _ name: String, _ value: String = "", identifier: String = "", inDialog: Bool = false) -> MacControlElement {
    MacControlElement(id: id, role: "AXTextField", name: name, value: value, identifier: identifier, inDialog: inDialog)
}

@MainActor
private final class Rig {
    static let textEdit = MacControlApp(pid: 7, bundle: "com.apple.TextEdit", name: "TextEdit")
    static let mail = MacControlApp(pid: 8, bundle: "com.apple.mail", name: "Mail")

    let access = FakeAccess()
    var front = Rig.textEdit
    var key: String? = "test-key"
    var isOn = true
    var secure = false
    var sinceInput: TimeInterval = .infinity
    var time = Date(timeIntervalSince1970: 1_000_000)
    var chordDown = true
    var reply = ""
    var holdsReply = false
    var gate: CheckedContinuation<Void, Never>?
    var asked: [(key: String, system: String, user: String)] = []
    var commands: [String] = []
    var knownApps = ["Calculator"]
    var states: [MacControlState] = []
    var escape = false
    var highlights = 0
    var isFramed = false
    private var waiting: [(Duration, AsyncStream<Void>.Continuation)] = []
    let defaults: UserDefaults
    private let suite = "com.lazynotch.app.tests.control.\(UUID().uuidString)"
    private(set) var store: MacControlStore!

    static var suites: [String] = []

    init() {
        defaults = UserDefaults(suiteName: suite)!
        Self.suites.append(suite)
        store = MacControlStore(.init(
            access: access,
            key: { [self] in key },
            ask: { [self] key, system, user in
                asked.append((key, system, user))
                if holdsReply { await withCheckedContinuation { gate = $0 } }
                return reply
            },
            isOn: { [self] in isOn },
            isSecureInput: { [self] in secure },
            frontApp: { [self] in front },
            appCommand: { [self] isOpen, name in
                guard knownApps.contains(name) else { return nil }
                commands.append("\(isOpen ? "open" : "close") \(name)")
                return name
            },
            language: { _ in "en" },
            secondsSinceOtherInput: { [self] in sinceInput },
            isChordDown: { [self] in chordDown },
            defaults: defaults,
            now: { [self] in time },
            sleep: { [self] duration in
                // The pacing passes at once; every timer waits for the test.
                if duration == MacControlStore.pace || duration == MacControlStore.settle { return }
                let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
                waiting.append((duration, continuation))
                for await _ in stream { return }
                throw CancellationError()
            },
            setEscape: { [self] in escape = $0 },
            present: { [self] in states.append($0) },
            highlight: { [self] in
                isFramed = $0 != nil
                if isFramed { highlights += 1 }
            }
        ))
    }

    func fire(_ duration: Duration) {
        let due = waiting.filter { $0.0 == duration }
        waiting.removeAll { $0.0 == duration }
        due.forEach { $0.1.yield() }
    }

    func isWaiting(_ duration: Duration) -> Bool { waiting.contains { $0.0 == duration } }

    var card: MacControlCard? {
        if case .asking(let card) = store.state { card } else { nil }
    }

    var message: String? {
        switch store.state {
        case .message(let text), .done(let text, _): text
        default: nil
        }
    }

    func wait(for condition: () -> Bool, file: StaticString = #filePath, line: UInt = #line) async {
        for _ in 0..<5000 {
            if condition() { return }
            await Task.yield()
        }
        XCTFail("Timed out in state \(store.state)", file: file, line: line)
    }

    /// Hold, speak, let go, up to the card or the end.
    func run(_ request: String = "do it") async {
        store.begin()
        store.finish(request)
        await wait { card != nil || message != nil }
    }

    func end(file: StaticString = #filePath, line: UInt = #line) async {
        await wait(for: { message != nil }, file: file, line: line)
    }

    func text(_ state: String) -> String { String(localized: String.LocalizationValue(state)) }

    /// A compose window with its To, Subject, body and Send.
    func compose(to: String = "sam@example.com", body: String = "") {
        front = Self.mail
        access.title = "New Message"
        access.elements = [
            button(1, "Send", identifier: "send"),
            field(2, "To", to, identifier: MacControlCore.mailTo),
            field(3, "Subject", "Late", identifier: MacControlCore.mailSubject),
            MacControlElement(id: 4, role: "AXWebArea", name: "Message", value: body),
        ]
    }
}

private let press = { (id: Int, name: String) in "{\"name\":\"\(name)\",\"press\":\"e\(id)\"}" }
private func steps(_ steps: String...) -> String { "{\"do\":[\(steps.joined(separator: ","))],\"done\":true}" }

@MainActor
final class MacControlStoreTests: XCTestCase {
    override func tearDown() async throws {
        for suite in Rig.suites { UserDefaults.standard.removePersistentDomain(forName: suite) }
        Rig.suites = []
    }

    private func note(_ rig: Rig, _ value: String = "Meet at 3pm") {
        rig.access.elements = [field(1, "Note", value)]
        rig.reply = steps(#"{"name":"Note","replace":"e1","old":"3pm","new":"4pm"}"#)
    }

    // MARK: - Doing and undoing

    func testAnEditChangesOnlyItsRangeIsReadBackAndCanBeUndoneOnce() async {
        let rig = Rig()
        note(rig)
        await rig.run("move it to 4pm")

        XCTAssertEqual(rig.access.done, ["write 1 8,3 4pm"])
        XCTAssertEqual(rig.store.state, .done(String(localized: "Done"), canUndo: true))
        XCTAssertEqual(rig.asked.count, 1)
        XCTAssertTrue(rig.asked[0].user.hasPrefix("Request: move it to 4pm\nWindow \"Untitled\":\ne1 AXTextField \"Note\""))

        rig.store.undo()
        await rig.wait { rig.message == String(localized: "Undone") }
        XCTAssertEqual(rig.access.value(1), "Meet at 3pm")
        rig.store.undo()
        XCTAssertEqual(rig.access.done.count, 2)
    }

    func testUndoLeavesTextThatWasEditedSince() async {
        let rig = Rig()
        note(rig)
        await rig.run()
        rig.access.elements[0].value = "Meet at 4pm sharp"
        rig.store.undo()
        await rig.wait { rig.message == MacControlProblem.changed.message }
        XCTAssertEqual(rig.access.value(1), "Meet at 4pm sharp")
    }

    func testTextThatChangedSinceTheListIsNotWritten() async {
        let rig = Rig()
        note(rig)
        rig.holdsReply = true
        rig.store.begin()
        rig.store.finish("x")
        await rig.wait { rig.gate != nil }
        rig.access.elements[0].value = "Meet at 3pm, room 2"
        rig.gate?.resume()
        await rig.end()
        XCTAssertEqual(rig.message, MacControlProblem.changed.message)
        XCTAssertEqual(rig.access.done, [])
    }

    func testAWriteTheAppIgnoredIsReported() async {
        let rig = Rig()
        note(rig)
        rig.access.ignoresWrites = true
        await rig.run()
        XCTAssertEqual(rig.message, MacControlProblem.notTaken.message)
    }

    // MARK: - The same element, or nothing

    func testTheSecondOfTwoSameNamedButtonsIsTheOnePressed() async {
        let rig = Rig()
        rig.access.elements = [button(1, "Info", row: "March"), button(2, "Info", row: "April")]
        rig.reply = steps(press(2, "Info"))
        await rig.run()
        XCTAssertEqual(rig.access.done, ["press 2"])
    }

    func testAListThatShiftedStopsInsteadOfPressingWhatIsThereNow() async {
        let rig = Rig()
        rig.access.elements = [button(1, "Info", row: "March"), button(2, "Info", row: "April")]
        rig.reply = steps(press(2, "Info"))
        rig.holdsReply = true
        rig.store.begin()
        rig.store.finish("x")
        await rig.wait { rig.gate != nil }
        // The same button now sits beside another row.
        rig.access.elements[1].rowText = "May"
        rig.gate?.resume()
        await rig.end()
        XCTAssertEqual(rig.message, MacControlProblem.changed.message)
        XCTAssertEqual(rig.access.done, [])
    }

    func testARenamedOrGreyedButtonIsNotPressed() async {
        for change in [{ (element: inout MacControlElement) in element.name = "Delete" }, { $0.isEnabled = false }] {
            let rig = Rig()
            rig.access.elements = [button(1, "Info")]
            rig.reply = steps(press(1, "Info"))
            rig.holdsReply = true
            rig.store.begin()
            rig.store.finish("x")
            await rig.wait { rig.gate != nil }
            change(&rig.access.elements[0])
            rig.gate?.resume()
            await rig.end()
            XCTAssertEqual(rig.access.done, [])
        }
    }

    // MARK: - Stops

    func testAnotherWindowAnotherAppOrTheUsersOwnInputStopsTheJob() async {
        let changes: [(MacControlProblem, (Rig) -> Void)] = [
            (.moved, { $0.access.windowIsFocused = false }),
            (.moved, { $0.front = Rig.mail }),
            (.userActed, { $0.sinceInput = 0; $0.time.addTimeInterval(1) }),
            (.switchedOff, { $0.isOn = false }),
            (.secureInput, { $0.secure = true }),
            (.tooLong, { $0.time.addTimeInterval(61) }),
        ]
        for (problem, change) in changes {
            let rig = Rig()
            note(rig)
            rig.holdsReply = true
            rig.store.begin()
            rig.store.finish("x")
            await rig.wait { rig.gate != nil }
            change(rig)
            rig.gate?.resume()
            await rig.end()
            XCTAssertEqual(rig.message, problem.message)
            XCTAssertEqual(rig.access.done, [], "\(problem)")
        }
    }

    func testAChangeBetweenStepsStopsBeforeTheNextOne() async {
        let rig = Rig()
        rig.access.elements = [button(1, "Info"), button(2, "More")]
        rig.reply = steps(press(1, "Info"), press(2, "More"))
        rig.access.onPress = { _ in rig.access.windowIsFocused = false }
        await rig.run()
        XCTAssertEqual(rig.access.done, ["press 1"])
        XCTAssertEqual(rig.message, MacControlProblem.moved.message)
    }

    func testAReplyThatComesAfterAStopIsDropped() async {
        let rig = Rig()
        note(rig)
        rig.holdsReply = true
        rig.store.begin()
        rig.store.finish("x")
        await rig.wait { rig.gate != nil }
        XCTAssertTrue(rig.escape, "Esc is held while the job runs")
        rig.store.stop()
        XCTAssertFalse(rig.escape)
        rig.gate?.resume()
        for _ in 0..<200 { await Task.yield() }
        XCTAssertEqual(rig.access.done, [])
        XCTAssertEqual(rig.message, String(localized: "Stopped"))
    }

    func testTheSixtySecondTimerEndsAStuckJob() async {
        let rig = Rig()
        note(rig)
        rig.holdsReply = true
        rig.store.begin()
        rig.store.finish("x")
        await rig.wait { rig.gate != nil && rig.isWaiting(MacControlStore.timeLimit) }
        rig.fire(MacControlStore.timeLimit)
        await rig.end()
        XCTAssertEqual(rig.message, MacControlProblem.tooLong.message)
        rig.gate?.resume()
    }

    // MARK: - Limits

    func testAnAppThatIsNotOnTheListIsNeverTouched() async {
        let rig = Rig()
        rig.front = MacControlApp(pid: 9, bundle: "com.apple.Safari", name: "Safari")
        await rig.run()
        XCTAssertEqual(rig.message, MacControlProblem.notAllowed("Safari").message)
        XCTAssertEqual([rig.access.touched, rig.access.reads, rig.asked.count], [0, 0, 0])
    }

    func testNoKeyNoCall() async {
        let rig = Rig()
        rig.key = nil
        await rig.run()
        XCTAssertEqual(rig.message, MacControlProblem.noKey.message)
        XCTAssertEqual(rig.asked.count, 0)
    }

    func testTheDailyLimitIsCountedPerDay() async {
        let rig = Rig()
        rig.defaults.set(2, forKey: MacControlStore.limitKey)
        rig.access.elements = [button(1, "Info")]
        rig.reply = steps(press(1, "Info"))
        await rig.run()
        await rig.run()
        await rig.run()
        XCTAssertEqual(rig.message, MacControlProblem.dailyLimit.message)
        XCTAssertEqual(rig.asked.count, 2)
        rig.time.addTimeInterval(86_400)
        await rig.run()
        XCTAssertEqual(rig.asked.count, 3)
    }

    func testAWindowTooBigOrMailsMainWindowEndsBeforeTheModel() async {
        let rig = Rig()
        rig.access.hitLimit = true
        await rig.run()
        XCTAssertEqual(rig.message, MacControlProblem.tooBig.message)

        rig.front = Rig.mail
        await rig.run()
        XCTAssertEqual(rig.message, MacControlProblem.mailWindow.message)
        XCTAssertEqual(rig.asked.count, 0)
    }

    func testOpenAndCloseUseNoModelAndNeedAnExactApp() async {
        let rig = Rig()
        await rig.run("Open Calculator.")
        await rig.run("close Calculator")
        XCTAssertEqual(rig.commands, ["open Calculator", "close Calculator"])
        XCTAssertEqual(rig.asked.count, 0)

        rig.access.elements = [button(1, "Info")]
        rig.reply = steps(press(1, "Info"))
        await rig.run("open the last one")
        XCTAssertEqual(rig.asked.count, 1, "no such app, so the model is asked")
    }

    // MARK: - The card

    func testARiskyPressAsksWithWhatTheWindowSaysAndTheRealButtonName() async {
        let rig = Rig()
        rig.access.elements = [button(1, "Delete", row: "Invoice from March")]
        rig.reply = steps(press(1, "Delete"))
        await rig.run("delete the harmless thing")

        XCTAssertEqual(rig.card?.app, "TextEdit")
        XCTAssertEqual(rig.card?.button, "Delete")
        XCTAssertEqual(rig.card?.rows.map(\.text), ["Untitled", "Invoice from March"])
        XCTAssertNil(rig.card?.sendsAt)
        XCTAssertEqual(rig.access.done, [])

        rig.store.approve()
        await rig.end()
        XCTAssertEqual(rig.access.done, ["press 1"])
    }

    func testNoAndThirtySecondsBothMeanNo() async {
        for answer in [{ (rig: Rig) in rig.store.refuse() }, { $0.fire(MacControlStore.cardExpires) }] {
            let rig = Rig()
            rig.access.elements = [button(1, "Delete")]
            rig.reply = steps(press(1, "Delete"))
            await rig.run()
            await rig.wait { rig.isWaiting(MacControlStore.cardExpires) }
            answer(rig)
            await rig.end()
            XCTAssertEqual(rig.access.done, [])
        }
    }

    func testHoldingBothKeysAgainSaysYesOnlyAfterItsTime() async {
        let rig = Rig()
        rig.access.elements = [button(1, "Delete")]
        rig.reply = steps(press(1, "Delete"))
        rig.store.keys(down: true)
        await rig.run()
        XCTAssertFalse(rig.isWaiting(MacControlStore.approveHold), "a press from before the card counts for nothing")

        rig.store.keys(down: true)
        rig.store.keys(down: false)
        for _ in 0..<50 { await Task.yield() }
        rig.fire(MacControlStore.approveHold)
        for _ in 0..<50 { await Task.yield() }
        XCTAssertNotNil(rig.card, "let go too soon")

        rig.store.keys(down: true)
        await rig.wait { rig.isWaiting(MacControlStore.approveHold) }
        rig.fire(MacControlStore.approveHold)
        await rig.end()
        XCTAssertEqual(rig.access.done, ["press 1"])
    }

    func testAYesIsNotEnoughIfTheCardNoLongerTellsTheTruth() async {
        let rig = Rig()
        rig.compose()
        rig.reply = steps(press(1, "Send"))
        await rig.run()
        rig.access.elements[1].value = "someone@else.com"
        rig.store.approve()
        await rig.end()
        XCTAssertEqual(rig.message, MacControlProblem.changed.message)
        XCTAssertEqual(rig.access.done, [])
    }

    func testMailsCardShowsWhoWhatAndTheBody() async {
        let rig = Rig()
        rig.compose(body: "See you soon")
        rig.reply = steps(press(1, "Send"))
        await rig.run()
        XCTAssertEqual(rig.card?.rows.map(\.text), ["New Message", "sam@example.com", "Late", "See you soon"])
        XCTAssertEqual(rig.card?.isSend, true)
    }

    // MARK: - The frame

    func testTheFrameIsOnTheItemAndGoesWhenTheWindowMoves() async {
        let rig = Rig()
        rig.access.elements = [button(1, "Delete")]
        rig.reply = steps(press(1, "Delete"))
        await rig.run()
        XCTAssertTrue(rig.isFramed)
        await rig.wait { rig.isWaiting(MacControlStore.framePoll) }
        rig.access.placed = CGRect(x: 40, y: 0, width: 10, height: 10)
        rig.fire(MacControlStore.framePoll)
        await rig.wait { !rig.isFramed }
        rig.store.refuse()
    }

    // MARK: - Auto-send

    private func send(_ rig: Rig, to: String = "sam@example.com") async {
        rig.defaults.set("auto", forKey: MacControlStore.modeKey)
        rig.compose(to: to)
        rig.reply = steps(press(1, "Send"))
        await rig.run()
    }

    func testAutoSendShowsTheCardThenGoesByItself() async {
        let rig = Rig()
        await send(rig)
        XCTAssertEqual(rig.card?.sendsAt, rig.time.addingTimeInterval(4))
        XCTAssertEqual(rig.access.done, [])
        await rig.wait { rig.isWaiting(MacControlStore.autoSend) }
        rig.fire(MacControlStore.autoSend)
        await rig.end()
        XCTAssertEqual(rig.access.done, ["press 1"])
    }

    func testEscOrDontSendDuringTheCountdownSendsNothing() async {
        for answer in [{ (rig: Rig) in rig.store.stop() }, { $0.store.refuse() }] {
            let rig = Rig()
            await send(rig)
            await rig.wait { rig.isWaiting(MacControlStore.autoSend) }
            answer(rig)
            rig.fire(MacControlStore.autoSend)
            for _ in 0..<200 { await Task.yield() }
            XCTAssertNil(rig.card)
            XCTAssertEqual(rig.access.done, [])
        }
    }

    func testAClickOrKeyDuringTheCountdownStopsIt() async {
        let rig = Rig()
        await send(rig)
        await rig.wait { rig.isWaiting(MacControlStore.autoSend) }
        rig.time.addTimeInterval(4)
        rig.sinceInput = 1
        rig.fire(MacControlStore.autoSend)
        await rig.end()
        XCTAssertEqual(rig.access.done, [])
    }

    func testSwitchingAutoSendOffOnTheCardStopsTheCountdownAndTheClickIsNotAStop() async {
        let rig = Rig()
        await send(rig)
        await rig.wait { rig.isWaiting(MacControlStore.autoSend) }
        rig.time.addTimeInterval(2)
        // The click on lazyNotch's own switch.
        rig.sinceInput = 0.01
        rig.store.setAutoSend(false)
        XCTAssertNil(rig.card?.sendsAt)
        XCTAssertEqual(rig.store.mode, .ask)
        rig.fire(MacControlStore.autoSend)
        for _ in 0..<100 { await Task.yield() }
        XCTAssertNotNil(rig.card)
        XCTAssertEqual(rig.access.done, [])

        rig.time.addTimeInterval(1)
        rig.sinceInput = 0.01
        rig.store.approve()
        await rig.end()
        XCTAssertEqual(rig.access.done, ["press 1"], "a click on the card's own button is not the user taking over")
    }

    func testSwitchingAutoSendOnFromTheCardCountsFromTheNextJob() async {
        let rig = Rig()
        rig.compose()
        rig.reply = steps(press(1, "Send"))
        await rig.run()
        rig.store.setAutoSend(true)
        XCTAssertNil(rig.card?.sendsAt)
        XCTAssertEqual(rig.card?.isAutoSendOn, true)
        rig.store.refuse()
        await rig.run()
        XCTAssertNotNil(rig.card?.sendsAt)
    }

    func testAutoSendStillAsksForEverythingElse() async {
        let rig = Rig()
        rig.defaults.set("auto", forKey: MacControlStore.modeKey)
        rig.access.elements = [button(1, "Delete")]
        rig.reply = steps(press(1, "Delete"))
        await rig.run()
        XCTAssertNil(rig.card?.sendsAt)
        rig.store.refuse()

        await send(rig, to: "\u{FFFC}")
        XCTAssertNil(rig.card?.sendsAt, "nobody readable on the card")
    }

    // MARK: - Typing into the new field

    private func reminder(_ rig: Rig, inDialog: Bool = false, moves: Bool = true) {
        rig.access.elements = [button(1, "Add Reminder"), field(2, "", inDialog: inDialog)]
        rig.access.onPress = { _ in if moves { rig.access.focused = 2 } }
        rig.reply = steps(press(1, "Add Reminder"), #"{"type":"Buy milk","confirm":true}"#)
    }

    func testTypeGoesIntoTheEmptyFieldThePressMovedTo() async {
        let rig = Rig()
        reminder(rig)
        await rig.run()
        XCTAssertEqual(rig.access.done, ["press 1", "write 2 0,0 Buy milk", "confirm 2"])
    }

    func testTypeStopsWhenTheCursorDidNotMoveOrTheFieldHasText() async {
        let still = Rig()
        reminder(still, moves: false)
        still.access.focused = 2
        await still.run()
        XCTAssertEqual(still.access.done, ["press 1"])

        let full = Rig()
        reminder(full)
        full.access.elements[1].value = "something"
        await full.run()
        XCTAssertEqual(full.access.done, ["press 1"])
        XCTAssertEqual(full.message, MacControlProblem.changed.message)
    }

    func testConfirmingInADialogAsks() async {
        let rig = Rig()
        reminder(rig, inDialog: true)
        await rig.run()
        XCTAssertNotNil(rig.card)
        XCTAssertEqual(rig.access.done, ["press 1"])
        rig.store.refuse()
    }

    // MARK: - After the review

    func testAutoSendAsksWhenTheCardCanNotShowEverythingAndEveryone() async {
        let breaks: [(Rig) -> Void] = [
            { $0.access.elements.removeAll(where: \.isWebArea) },
            { $0.access.hitLimit = true },
            { $0.access.elements.append(field(5, "Cc", "\u{FFFC}", identifier: "Mail.ccField")) },
        ]
        for (index, spoil) in breaks.enumerated() {
            let rig = Rig()
            rig.defaults.set("auto", forKey: MacControlStore.modeKey)
            rig.compose(body: "Hi")
            spoil(rig)
            rig.reply = steps(press(1, "Send"))
            await rig.run()
            XCTAssertNotNil(rig.card, "\(index)")
            XCTAssertNil(rig.card?.sendsAt, "\(index)")
            if index == 2 {
                XCTAssertTrue(rig.card?.rows.contains { $0.label == "Cc" && !$0.text.contains("\u{FFFC}") } == true)
            }
            rig.store.refuse()
        }
    }

    func testTypingWhileMailsBodyIsWrittenStopsIt() async {
        let rig = Rig()
        write(rig, then: press(1, "Send"))
        rig.time.addTimeInterval(1)
        rig.access.onType = { _ in
            rig.time.addTimeInterval(1)
            rig.sinceInput = 0
        }
        await rig.run()
        XCTAssertEqual(rig.access.typedChunks.count, 1)
        XCTAssertEqual(rig.message, MacControlProblem.userActed.message)
        XCTAssertFalse(rig.access.done.contains("press 1"))
    }

    func testTextTypedRightBeforeTheWriteIsKept() async {
        let rig = Rig()
        note(rig)
        rig.access.onReplace = { rig.access.elements[0].value = "xMeet at 3pm" }
        await rig.run()
        XCTAssertEqual(rig.access.value(1), "xMeet at 3pm")
        XCTAssertEqual(rig.message, MacControlProblem.notTaken.message)
    }

    func testAJobThatStopsHalfwayCanStillBeUndone() async {
        let rig = Rig()
        rig.access.elements = [field(1, "Note", "Meet at 3pm"), button(2, "Bold")]
        rig.reply = steps(#"{"name":"Note","replace":"e1","old":"3pm","new":"4pm"}"#, press(2, "Bold"))
        rig.access.onReplace = { rig.access.elements[1].name = "Italic" }
        await rig.run()
        XCTAssertEqual(rig.store.state, .done(MacControlProblem.changed.message, canUndo: true))
        XCTAssertEqual(rig.access.value(1), "Meet at 4pm")
        rig.store.undo()
        await rig.wait { rig.message == rig.text("Undone") }
        XCTAssertEqual(rig.access.value(1), "Meet at 3pm")
    }

    func testAnAddressThatBecameATokenIsNotAFailedWrite() async {
        let rig = Rig()
        rig.compose(to: "")
        rig.access.elements.append(button(6, "Bold"))
        rig.reply = steps(#"{"name":"To","fill":"e2","text":"Sam"}"#, press(6, "Bold"))
        rig.access.onPress = { _ in rig.access.elements[1].value = "\u{FFFC}" }
        await rig.run()
        XCTAssertEqual(rig.message, rig.text("Done"))
    }

    // MARK: - Mail's body

    private let longText = "Sorry, I will be ten minutes late.\nSee you there."
    private func write(_ rig: Rig, then more: String? = nil) {
        rig.compose()
        let fill = "{\"name\":\"Message\",\"fill\":\"e4\",\"text\":\(String(decoding: try! JSONEncoder().encode(longText), as: UTF8.self))}"
        rig.reply = more.map { steps(fill, $0) } ?? steps(fill)
    }

    func testTheBodyIsTypedInPiecesWithNoNewlineAndReadBack() async {
        let rig = Rig()
        write(rig)
        await rig.run()
        XCTAssertEqual(rig.access.typedChunks.joined(), "Sorry, I will be ten minutes late. See you there.")
        XCTAssertTrue(rig.access.typedChunks.allSatisfy { $0.utf16.count <= 16 && !$0.contains(where: \.isNewline) })
        XCTAssertEqual(rig.access.typedTo, [Rig.mail.pid])
        XCTAssertEqual(rig.access.done, ["cursor top"])
        XCTAssertEqual(rig.message, String(localized: "Done"))
    }

    func testAnotherAppComingForwardMidTextStopsTheTyping() async {
        let rig = Rig()
        write(rig, then: press(1, "Send"))
        rig.access.onType = { _ in rig.front = Rig.textEdit }
        await rig.run()
        XCTAssertEqual(rig.access.typedChunks.count, 1)
        XCTAssertEqual(rig.message, MacControlProblem.moved.message)
        XCTAssertFalse(rig.access.done.contains("press 1"))
    }

    func testWithTheCursorElsewhereNothingIsTyped() async {
        let rig = Rig()
        write(rig)
        rig.access.bodyFocused = false
        await rig.run()
        XCTAssertEqual(rig.access.typedChunks, [])

        let selected = Rig()
        write(selected)
        selected.access.bodySelects = false
        await selected.run()
        XCTAssertEqual(selected.access.typedChunks, [], "text is selected, which typing would replace")
    }

    func testAChangedReadBackNeverGoesOnToSend() async {
        let rig = Rig()
        rig.defaults.set("auto", forKey: MacControlStore.modeKey)
        write(rig, then: press(1, "Send"))
        rig.access.land = { body, chunk in body.isEmpty ? String(chunk.dropLast()) : body + chunk }
        await rig.run()
        XCTAssertEqual(rig.message, MacControlProblem.notTaken.message)
        XCTAssertNil(rig.card)
        XCTAssertFalse(rig.access.done.contains("press 1"))
    }

    func testSecureInputMidTextStops() async {
        let rig = Rig()
        write(rig)
        rig.access.onType = { _ in rig.secure = true }
        await rig.run()
        XCTAssertEqual(rig.access.typedChunks.count, 1)
    }

    func testABodyThatAlreadyHadTextDoesNotSendByItself() async {
        let rig = Rig()
        rig.defaults.set("auto", forKey: MacControlStore.modeKey)
        rig.compose(body: "-- Sam")
        rig.access.land = { body, chunk in
            // Typed at the top, above the signature.
            body.hasSuffix("-- Sam") ? String(body.dropLast(6)) + chunk + "-- Sam" : body + chunk
        }
        rig.reply = steps(#"{"name":"Message","fill":"e4","text":"Hi"}"#, press(1, "Send"))
        await rig.run()
        XCTAssertNotNil(rig.card)
        XCTAssertNil(rig.card?.sendsAt)
        rig.store.refuse()
    }

    func testNoOtherAppCanReachTheTypingRoute() async {
        let rig = Rig()
        rig.access.elements = [
            field(3, "Subject", identifier: MacControlCore.mailSubject),
            MacControlElement(id: 4, role: "AXWebArea", name: "Message"),
        ]
        rig.reply = steps(#"{"name":"Message","fill":"e4","text":"Hi"}"#)
        await rig.run()
        XCTAssertEqual(rig.access.typedChunks, [])
        XCTAssertEqual(rig.message, MacControlProblem.notUnderstood.message)
    }
}

/// The two keys, the monitor, and the dictation that turns into a job.
@MainActor
final class MacControlKeyTests: XCTestCase {
    private let option = NSEvent.ModifierFlags.option.rawValue | UInt(NX_DEVICERALTKEYMASK)
    private let command = NSEvent.ModifierFlags.command.rawValue | UInt(NX_DEVICERCMDKEYMASK)

    func testEitherKeyFirstStartsAndEitherComingUpEnds() {
        for (first, second, code) in [(option, command, UInt16(54)), (command, option, UInt16(61))] {
            var chord = VoiceChordDetector()
            XCTAssertNil(chord.flagsChanged(keyCode: 0, flags: first))
            XCTAssertEqual(chord.flagsChanged(keyCode: code, flags: first | second), .arm)
            XCTAssertEqual(chord.holdElapsed(), .start)
            XCTAssertEqual(chord.flagsChanged(keyCode: code, flags: first), .finish)
        }
    }

    func testAnotherKeyOrModifierCancelsAndDoesNotRearm() {
        var chord = VoiceChordDetector()
        _ = chord.flagsChanged(keyCode: 54, flags: option | command)
        XCTAssertEqual(chord.keyPressed(), .cancel)
        XCTAssertNil(chord.flagsChanged(keyCode: 56, flags: option | command))
        _ = chord.flagsChanged(keyCode: 54, flags: 0)
        XCTAssertNil(chord.flagsChanged(keyCode: 54, flags: option | command | NSEvent.ModifierFlags.shift.rawValue))
    }

    func testWhileTheSwitchIsOffTheLiveHooksBuildNothing() {
        let hooks = MacControlHooks.live
        hooks.drop()
        hooks.stop()
        hooks.keys(true)
        XCTAssertFalse(hooks.isAsking())
        XCTAssertFalse(MacControlStore.isCreated)
    }

    private func event(_ code: UInt16, _ flags: UInt) -> NSEvent {
        NSEvent.keyEvent(
            with: .flagsChanged, location: .zero, modifierFlags: .init(rawValue: flags), timestamp: 0, windowNumber: 0,
            context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: code
        )!
    }

    private func actions(controlOn: Bool, _ events: [NSEvent]) async -> [String] {
        var seen: [String] = []
        let monitor = VoiceKeyMonitor(
            isCommandOn: { true }, isControlOn: { controlOn }, onControl: { seen.append("control \($0)") },
            onAction: { seen.append("\($0) \($1)") }
        )
        events.forEach(monitor.handle)
        try? await Task.sleep(for: VoiceKeyDetector.holdDelay * 2)
        return seen
    }

    func testTheSecondKeyDoesNotCancelTheFirstOnesDictationWhileTheSwitchIsOn() async {
        let seen = await actions(controlOn: true, [event(61, option), event(54, option | command)])
        XCTAssertEqual(seen, ["control arm", "control start"])
    }

    func testWithTheSwitchOffTheKeysBehaveAsBefore() async {
        let seen = await actions(controlOn: false, [event(61, option), event(54, option | command)])
        XCTAssertEqual(seen, ["option cancel"])
    }

    func testATappedSecondKeyStillCancels() async {
        let seen = await actions(controlOn: true, [event(61, option), event(54, option | command), event(54, option)])
        XCTAssertEqual(seen, ["control arm", "option cancel", "command cancel", "control cancel"])
    }
}
