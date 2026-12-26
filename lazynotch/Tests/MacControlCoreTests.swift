import XCTest
@testable import lazynotch

/// A window made of values, so the walk's limits and skips need no Accessibility.
private struct FakeNode: MacControlNode {
    var role = "AXGroup"
    var subrole = ""
    var name = ""
    var value = ""
    var identifier = ""
    var isEnabled = true
    var children: [FakeNode] = []
}

private func button(_ name: String, identifier: String = "") -> FakeNode {
    FakeNode(role: "AXButton", name: name, identifier: identifier)
}

private func field(_ name: String, _ value: String = "", role: String = "AXTextArea") -> FakeNode {
    FakeNode(role: role, name: name, value: value)
}

private func element(
    _ id: Int = 1, _ role: String = "AXButton", _ name: String, value: String = "", identifier: String = "",
    inDialog: Bool = false, isEnabled: Bool = true
) -> MacControlElement {
    MacControlElement(
        id: id, role: role, name: name, value: value, identifier: identifier, isEnabled: isEnabled, inDialog: inDialog
    )
}

final class MacControlCoreTests: XCTestCase {
    private let shown: [Int: MacControlElement] = [
        1: element(1, "AXButton", "Add Reminder"),
        2: element(2, "AXTextArea", "Note", value: "Meet at 3pm"),
        3: element(3, "AXTextField", "Subject"),
        4: element(4, "AXWebArea", "Message", value: "-- Sam"),
    ]

    private func assertFails(
        _ reply: String, _ problem: MacControlProblem, file: StaticString = #filePath, line: UInt = #line
    ) {
        XCTAssertThrowsError(try MacControlCore.plan(from: reply, shown: shown), file: file, line: line) {
            XCTAssertEqual($0 as? MacControlProblem, problem, reply, file: file, line: line)
        }
    }

    // MARK: - List

    func testSameNamedButtonsGetTheirRowsText() {
        func row(_ text: String) -> FakeNode {
            FakeNode(role: "AXRow", children: [FakeNode(role: "AXStaticText", value: text), button("Delete")])
        }
        let window = FakeNode(children: [row("Invoice from March"), row("Lunch on Friday")])
        let snapshot = MacControlTree.read(window).snapshot
        let list = MacControlCore.list(snapshot, bundle: "com.apple.TextEdit").text

        XCTAssertEqual(snapshot.elements.map(\.role), ["AXButton", "AXButton"], "row text is not listed by itself")
        XCTAssertTrue(list.contains(#"e1 AXButton "Delete" (in row "Invoice from March")"#), list)
        XCTAssertTrue(list.contains(#"e2 AXButton "Delete" (in row "Lunch on Friday")"#), list)
    }

    func testARowsTextIsLeftOutWhenTheNameIsAlreadyUnique() {
        let window = FakeNode(children: [
            FakeNode(role: "AXRow", children: [FakeNode(role: "AXStaticText", value: "private line"), button("Info")]),
            FakeNode(role: "AXRow", children: [FakeNode(role: "AXStaticText", value: "no buttons here")]),
        ])
        let list = MacControlCore.list(MacControlTree.read(window).snapshot, bundle: "com.apple.Notes").text
        XCTAssertFalse(list.contains("private line"))
        XCTAssertFalse(list.contains("no buttons here"))
    }

    func testWebAreasAreNotEnteredAndPasswordFieldsAreNotRead() {
        let window = FakeNode(children: [
            FakeNode(role: "AXWebArea", children: [button("Inside the page"), FakeNode(role: "AXStaticText", value: "page text")]),
            FakeNode(role: "AXTextField", subrole: "AXSecureTextField", name: "Password", value: "hunter2"),
            button("Outside"),
        ])
        // Mail's main window, with no subject field, is not entered either.
        let snapshot = MacControlTree.read(window, isMail: true).snapshot
        let other = MacControlCore.list(snapshot, bundle: "com.apple.Notes").text
        let mail = MacControlCore.list(snapshot, bundle: MacControlCore.mail).text

        XCTAssertFalse(snapshot.elements.contains { $0.name == "Inside the page" || $0.value == "hunter2" })
        XCTAssertFalse(mail.contains("page text"))
        XCTAssertFalse(other.contains("AXWebArea"))
        XCTAssertFalse(mail.contains("AXWebArea"))
        XCTAssertFalse(mail.contains("Password"))
    }

    func testAComposeWindowsBodyIsReadFromItsStaticTextsForMailOnly() {
        let body = FakeNode(role: "AXWebArea", children: [
            FakeNode(children: [FakeNode(role: "AXStaticText", value: "Hello"), button("link")]),
            FakeNode(role: "AXStaticText", value: "-- Sam"),
        ])
        let subject = FakeNode(role: "AXTextField", name: "Subject", identifier: MacControlCore.mailSubject)
        let window = FakeNode(children: [subject, body])
        let snapshot = MacControlTree.read(window, isMail: true).snapshot

        XCTAssertEqual(snapshot.elements.last?.value, "Hello\n-- Sam")
        XCTAssertTrue(MacControlCore.list(snapshot, bundle: MacControlCore.mail).text.contains(#"AXWebArea "Message" = "Hello\n-- Sam""#))
        XCTAssertEqual(MacControlTree.read(window).snapshot.elements.last?.value, "", "read as Mail only")
        for bundle in ["com.apple.Notes", "com.apple.TextEdit"] {
            XCTAssertFalse(MacControlCore.list(snapshot, bundle: bundle).text.contains("AXWebArea"), bundle)
            XCTAssertFalse(snapshot.elements.contains { MacControlCore.isMailBody($0, in: snapshot, bundle: bundle) })
        }
    }

    func testReadingStopsAtTheElementLimitAndSaysSo() {
        let snapshot = MacControlTree.read(FakeNode(children: (0..<500).map { button("B\($0)") })).snapshot
        XCTAssertEqual(snapshot.elements.count, MacControlCore.maximumElements)
        XCTAssertTrue(snapshot.hitLimit)
        XCTAssertTrue(snapshot.isUsable)
        XCTAssertTrue(MacControlCore.list(snapshot, bundle: "").text.hasSuffix("(the window holds more than is listed)"))
    }

    func testAWindowThatHitsALimitWithNothingToUseIsTooBig() {
        let snapshot = MacControlTree.read(FakeNode(children: (0..<500).map { _ in FakeNode() })).snapshot
        XCTAssertFalse(snapshot.isUsable)
    }

    func testReadingStopsAfterOneSecond() {
        var clock = Date(timeIntervalSince1970: 0)
        let snapshot = MacControlTree.read(FakeNode(children: (0..<50).map { button("B\($0)") })) {
            defer { clock.addTimeInterval(0.3) }
            return clock
        }.snapshot
        XCTAssertTrue(snapshot.hitLimit)
        XCTAssertLessThan(snapshot.elements.count, 10)
    }

    func testALongValueIsKeptWholeForEditingAndMarkedWhereTheListCutsIt() throws {
        let long = String(repeating: "word ", count: 4000) + "the end"
        let snapshot = MacControlTree.read(FakeNode(children: [field("Note", long)])).snapshot
        let (list, shown) = MacControlCore.list(snapshot, bundle: "com.apple.TextEdit")

        XCTAssertLessThanOrEqual(list.count, MacControlCore.maximumCharacters + 60)
        XCTAssertTrue(list.contains("… [cut]"), "a cut value is marked")
        XCTAssertEqual(shown[1]?.value, long)

        // Text past 600 characters, and past the cut, is still edited in place and nothing is lost.
        let edit = try MacControlCore.edit(.replace(1, old: "the end", new: "done"), to: long)
        XCTAssertEqual(MacControlCore.applying(edit, to: long), String(repeating: "word ", count: 4000) + "done")
    }

    func testAValueOver600CharactersThatFitsIsListedWhole() {
        let text = String(repeating: "a", count: 6_504)
        let snapshot = MacControlSnapshot(elements: [element(1, "AXTextArea", "Note", value: text)])
        XCTAssertTrue(MacControlCore.list(snapshot, bundle: "").text.contains(text))
    }

    // MARK: - Reply

    func testEveryStepShapeParses() throws {
        let plan = try MacControlCore.plan(from: """
        ```json
        {"do":[{"name":"Add Reminder","press":"e1"},{"type":"Buy milk","confirm":true},
        {"name":"Note","replace":"e2","old":"3pm","new":"4pm"},{"name":"Note","append":"e2","text":"!"},
        {"name":"Subject","fill":"e3","text":"Hi","risky":true}],"done":true}
        ```
        """, shown: shown)
        XCTAssertEqual(plan.steps.map(\.step), [
            .press(1), .type("Buy milk", confirm: true), .replace(2, old: "3pm", new: "4pm"), .append(2, "!"), .fill(3, "Hi"),
        ])
        XCTAssertEqual(plan.steps.map(\.isRisky), [false, false, false, false, true])
    }

    func testAnythingUnknownRefusesTheWholeReply() {
        assertFails("Sure, here you go", .notUnderstood)
        assertFails(#"Here: {"do":[{"name":"Add Reminder","press":"e1"}]}"#, .notUnderstood)
        assertFails(#"{"do":[{"name":"Add Reminder","click":"e1"}]}"#, .notUnderstood)
        assertFails(#"{"do":[{"name":"Add Reminder","press":"e9"}]}"#, .notUnderstood)
        assertFails(#"{"do":[{"press":"e1"}]}"#, .notUnderstood)
        assertFails(#"{"do":[{"name":"Add Reminder","press":"e1","text":"x"}]}"#, .notUnderstood)
        assertFails(#"{"do":[{"name":"Add Reminder","press":"e1"}],"then":"x"}"#, .notUnderstood)
        assertFails(#"{"do":[{"name":"Add Reminder","press":"e1","risky":"no"}]}"#, .notUnderstood)
        assertFails(#"{"do":[{"name":"Note","set":"e2","text":"whole new text"}]}"#, .notUnderstood)
        assertFails(#"{"do":[{"name":"Note","press":"e2"}]}"#, .notUnderstood)
    }

    func testANameThatIsNotTheItemsRefuses() {
        assertFails(#"{"do":[{"name":"Delete","press":"e1"}]}"#, .notUnderstood)
    }

    func testTypeIsOnlyAllowedRightAfterAPress() {
        assertFails(#"{"do":[{"type":"hello"}]}"#, .notUnderstood)
        assertFails(#"{"do":[{"name":"Subject","fill":"e3","text":"a"},{"type":"hello"}]}"#, .notUnderstood)
    }

    func testMailsBodyTakesFillAndAppendButNeverReplace() throws {
        let plan = try MacControlCore.plan(from: #"{"do":[{"name":"Message","fill":"e4","text":"Hi"},{"name":"Message","append":"e4","text":"Bye"}]}"#, shown: shown)
        XCTAssertEqual(plan.steps.map(\.step), [.fill(4, "Hi"), .append(4, "Bye")])
        assertFails(#"{"do":[{"name":"Subject","fill":"e3","text":"Hi"},{"name":"Message","replace":"e4","old":"Sam","new":"x"}]}"#, .mailAddOnly)
        assertFails(#"{"do":[{"name":"Message","press":"e4"}]}"#, .notUnderstood)
    }

    func testNewlinesNeverBecomeKeys() {
        XCTAssertEqual(MacControlCore.typed("a\nb\r\nc\td\u{1b}e\u{2028}f\u{3}g"), "a b c d e f g")
        XCTAssertEqual(MacControlCore.typed("a\u{F700}b\u{F728}c"), "a b c", "AppKit's arrow and delete keys")
        XCTAssertEqual(MacControlCore.typed("👨‍👩‍👧"), "👨‍👩‍👧")
    }

    func testChunksAreSmallAndNeverSplitACharacter() throws {
        let text = String(repeating: "a", count: 15) + "🎉 こんにちは" + String(repeating: "👨‍👩‍👧", count: 5)
        let chunks = try MacControlCore.chunks(text)
        XCTAssertTrue(chunks.allSatisfy { $0.utf16.count <= MacControlCore.chunkLimit })
        XCTAssertEqual(chunks.joined(), text)
        XCTAssertEqual(chunks.map(\.count).reduce(0, +), text.count)
    }

    func testTheBodyReadBackMustKeepEverythingElse() {
        func took(_ after: String, append: Bool) -> Bool {
            MacControlCore.bodyTook("Hi there", before: "-- Sam", after: after, isAppend: append)
        }
        XCTAssertTrue(took("-- Sam\nHi\u{a0}there", append: true))
        XCTAssertTrue(took("Hi there\n-- Sam", append: false))
        XCTAssertFalse(took("Hi there\n-- Sam", append: true), "append goes at the end")
        XCTAssertFalse(took("-- Hi thereSam", append: false), "landed inside")
        XCTAssertFalse(took("-- Sam", append: false), "nothing typed")
        XCTAssertFalse(took("Hi there", append: false), "the signature is gone")
    }

    func testCannotAndTooManyStepsEndTheJob() {
        assertFails(#"{"do":[],"cannot":"no attach button"}"#, .noWay)
        assertFails(#"{"do":[{"name":"Add Reminder","press":"e1"}],"cannot":"only part"}"#, .noWay)
        let press = #"{"name":"Add Reminder","press":"e1"}"#
        assertFails(#"{"do":["# + Array(repeating: press, count: 11).joined(separator: ",") + "]}", .tooManySteps)
    }

    // MARK: - Edits

    func testReplaceNeedsTheTextExactlyOnce() {
        assertFails(#"{"do":[{"name":"Note","replace":"e2","old":"5pm","new":"4pm"}]}"#, .textNotOnce)
        XCTAssertThrowsError(try MacControlCore.edit(.replace(1, old: "a", new: "b"), to: "a a"))
        XCTAssertThrowsError(try MacControlCore.edit(.replace(1, old: "aa", new: "b"), to: "aaa"), "overlapping is twice")
    }

    func testFillNeedsAnEmptyField() {
        assertFails(#"{"do":[{"name":"Note","fill":"e2","text":"x"}]}"#, .fieldNotEmpty)
    }

    func testEditRangesCountUTF16() throws {
        let text = "🎉 会議は3時 🎉"
        let edit = try MacControlCore.edit(.replace(1, old: "3時", new: "4時"), to: text)
        XCTAssertEqual(edit.range, NSRange(location: 6, length: 2))
        XCTAssertEqual(MacControlCore.applying(edit, to: text), "🎉 会議は4時 🎉")
        XCTAssertEqual(try MacControlCore.edit(.append(1, "x"), to: text).range.location, text.utf16.count)
    }

    func testRevertingTouchesOnlyWhatChanged() {
        for (before, now) in [("Meet at 3pm ok", "Meet at 4pm ok"), ("a🎉b", "a🎊b"), ("", "new"), ("aaa", "aaaa")] {
            let edit = MacControlCore.reverting(now, to: before)
            XCTAssertEqual(MacControlCore.applying(edit, to: now), before)
        }
        XCTAssertEqual(MacControlCore.reverting("Meet at 4pm ok", to: "Meet at 3pm ok").range.length, 1)
    }

    // MARK: - Risk

    func testRiskyNamesInTheFiveLanguagesAndTheExtraWords() {
        let names = [
            "Send", "Delete Note", "Discard", "Don't Save", "Don’t Save", "Reply All", "Sign Out", "Move to Bin",
            "Uninstall", "Resend", "取消",
            "削除", "メールを送信", "보내기", "삭제", "Xóa", "Gửi", "删除", "发送", "刪除", "傳送",
        ]
        for name in names {
            XCTAssertTrue(MacControlRisk.isRisky(element(1, "AXButton", name), language: "en", modelSays: false), name)
        }
        for name in ["Add Reminder", "Add Event", "Bold", "New Note", "追加"] {
            XCTAssertFalse(MacControlRisk.isRisky(element(1, "AXButton", name), language: "en-GB", modelSays: false), name)
        }
    }

    func testNonEnglishNamesTheListDoesNotCoverAlwaysAsk() {
        for name in ["Удалить", "حذف", "Διαγραφή", "", "+"] {
            XCTAssertTrue(MacControlRisk.isRisky(element(1, "AXButton", name), language: "en", modelSays: false), name)
        }
        // German is Latin script, so only the app's language can tell.
        XCTAssertTrue(MacControlRisk.isRisky(element(1, "AXButton", "Löschen"), language: "de-DE", modelSays: false))
    }

    func testTheModelADialogOrTheIdentifierCanEachMakeItAsk() {
        XCTAssertTrue(MacControlRisk.isRisky(element(1, "AXButton", "OK"), language: "en", modelSays: true))
        XCTAssertTrue(MacControlRisk.isRisky(element(1, "AXButton", "OK", inDialog: true), language: "en", modelSays: false))
        XCTAssertTrue(MacControlRisk.isRisky(element(1, "AXButton", "Done", identifier: "moveToTrash"), language: "en", modelSays: false))
    }

    func testModeOnlyLetsMailsOwnSendGoByItself() {
        let send = element(1, "AXButton", "Send", identifier: "send")
        func verdict(
            _ element: MacControlElement, bundle: String = MacControlCore.mail, mode: MacControlRisk.Mode = .auto,
            modelSays: Bool = false, readable: Bool = true
        ) -> MacControlRisk.Verdict {
            MacControlRisk.verdict(element, bundle: bundle, language: "en", modelSays: modelSays, mode: mode, recipientIsReadable: readable)
        }
        XCTAssertEqual(verdict(send), .countdown)
        XCTAssertEqual(verdict(send, mode: .ask), .ask)
        XCTAssertEqual(verdict(send, modelSays: true), .ask)
        XCTAssertEqual(verdict(send, readable: false), .ask)
        XCTAssertEqual(verdict(send, bundle: "com.apple.Notes"), .ask)
        XCTAssertEqual(verdict(element(1, "AXButton", "Send", identifier: "send", inDialog: true)), .ask)
        XCTAssertEqual(verdict(element(1, "AXButton", "Send")), .ask, "not the checked button")
        XCTAssertEqual(verdict(element(1, "AXButton", "Send Later", identifier: "send")), .ask)
        XCTAssertEqual(verdict(element(1, "AXButton", "Delete")), .ask)
        XCTAssertEqual(verdict(element(1, "AXButton", "Bold")), .go)
    }

    // MARK: - Open and close

    func testOpenAndCloseAreReadWithoutTheModel() {
        XCTAssertEqual(MacControlCore.appCommand("Open Notes.")?.name, "Notes")
        XCTAssertEqual(MacControlCore.appCommand("quit Mail")?.isOpen, false)
        XCTAssertNil(MacControlCore.appCommand("Add milk to my list"))
        XCTAssertNil(MacControlCore.appCommand("open"))
    }
}

/// The walk and the row reader over values: what the live layer shares with these tests.
final class MacControlRowTests: XCTestCase {
    func testARowGivesItsButtonsAndOneLineOfText() {
        let row = MacControlTree.row(FakeNode(role: "AXRow", children: [
            FakeNode(role: "AXStaticText", value: "Invoice"), FakeNode(role: "AXStaticText", value: "more"), button("Delete"),
        ]))
        XCTAssertEqual(row.buttons.map(\.0.name), ["Delete"])
        XCTAssertEqual(row.text, "Invoice")
    }
}
