import AppKit
import XCTest
@testable import lazynotch

@MainActor
final class RewriteUpgradesTests: XCTestCase {
    func testUserChipsDecodeAndDropBlankEntries() {
        let json = #"[{"title": "Friendlier", "instruction": "Be warm."}, {"title": " ", "instruction": "x"}]"#
        XCTAssertEqual(RewriteChip.decodeList(Data(json.utf8)), [RewriteChip(title: "Friendlier", instruction: "Be warm.")])
    }

    func testMissingOrMalformedChipsFileFallsBackToNoUserChips() {
        XCTAssertEqual(RewriteChip.decodeList(nil), [])
        XCTAssertEqual(RewriteChip.decodeList(Data("not json".utf8)), [])
        XCTAssertEqual(RewriteChip.decodeList(Data(#"{"title": "a", "instruction": "b"}"#.utf8)), [])
        XCTAssertEqual(RewriteChip.decodeList(Data(RewriteChip.exampleFile.utf8)).count, 1)
    }

    func testClipboardHistorySkipsPasswordManagerEntries() {
        let history = ClipboardHistory()
        history.record("hunter2", types: ["public.utf8-plain-text", "org.nspasteboard.ConcealedType"])
        history.record("otp", types: ["public.utf8-plain-text", "org.nspasteboard.TransientType"])
        history.record("hello", types: ["public.utf8-plain-text"])
        XCTAssertEqual(history.entries, ["hello"])
    }

    func testLoadClipboardRefusesConcealedContent() {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("lazynotch-test-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString("hunter2", forType: .string)
        pasteboard.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"))
        let store = AskStore(runner: { _ in "" })

        store.loadClipboard(from: pasteboard)

        XCTAssertEqual(store.sourceText, "")
        XCTAssertEqual(store.commandNote, "The clipboard holds a password or other secret, so it wasn't used.")
    }

    func testLoadClipboardTakesPlainText() {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("lazynotch-test-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        pasteboard.clearContents()
        pasteboard.setString("a draft to fix", forType: .string)
        let store = AskStore(runner: { _ in "" })

        store.loadClipboard(from: pasteboard)

        XCTAssertEqual(store.sourceText, "a draft to fix")
    }

    private func scratchPasteboard(_ text: String, concealed: Bool = false) -> NSPasteboard {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("lazynotch-test-\(UUID().uuidString)"))
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        if concealed { pasteboard.setData(Data(), forType: NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")) }
        return pasteboard
    }

    func testOpeningTabLoadsClipboardOnlyWhenNothingIsLoaded() {
        let empty = AskStore(runner: { _ in "" })
        let board = scratchPasteboard("fresh text")
        defer { board.releaseGlobally() }
        empty.loadClipboardIfEmpty(from: board)
        XCTAssertEqual(empty.sourceText, "fresh text")

        let loaded = AskStore(runner: { _ in "" })
        loaded.setSource("already here")
        loaded.loadClipboardIfEmpty(from: board)
        XCTAssertEqual(loaded.sourceText, "already here")

        let typing = AskStore(runner: { _ in "" })
        typing.instruction = "make it shorter"
        typing.loadClipboardIfEmpty(from: board)
        XCTAssertEqual(typing.sourceText, "")
    }

    func testTabSwitchDoesNotLoadInAgentMode() {
        let board = scratchPasteboard("fresh text")
        defer { board.releaseGlobally() }
        let store = AskStore(runner: { _ in "" })
        store.isAgentMode = true
        store.loadClipboardIfEmpty(from: board)
        XCTAssertEqual(store.sourceText, "")
        XCTAssertTrue(store.isAgentMode)
    }

    func testOnlyAnExplicitTabSwitchLoadsTheClipboard() {
        // Restoring the Rewrite tab on open selects nothing: PanelRoute reports no change, so no caller reaches the load.
        var nav = PanelNavigation()
        nav.openAux(.ask)
        nav.collapse()
        XCTAssertFalse(nav.selectTab(.ask))
        // Switching to it from another tab is a change, and the store then loads into an empty source.
        nav.openAux(.media)
        XCTAssertTrue(nav.selectTab(.ask))
        let board = scratchPasteboard("fresh text")
        defer { board.releaseGlobally() }
        let store = AskStore(runner: { _ in "" })
        store.loadClipboardIfEmpty(from: board)
        XCTAssertEqual(store.sourceText, "fresh text")
    }

    func testOpeningTabRespectsPasswordGuard() {
        let board = scratchPasteboard("hunter2", concealed: true)
        defer { board.releaseGlobally() }
        let store = AskStore(runner: { _ in "" })
        store.loadClipboardIfEmpty(from: board)
        XCTAssertEqual(store.sourceText, "")
    }

    func testClipboardHistoryKeepsNineDistinctNewestFirst() {
        let history = ClipboardHistory()
        for number in 1...10 { history.record("\(number)", types: []) }
        history.record("5", types: [])
        history.record("  ", types: [])
        XCTAssertEqual(history.entries, ["5", "10", "9", "8", "7", "6", "4", "3", "2"])
    }

    func testQuickCommandsParse() {
        XCTAssertEqual(RewriteCommand("> task buy milk"), .task("buy milk"))
        XCTAssertEqual(RewriteCommand(">focus 45"), .focus(minutes: 45))
        XCTAssertEqual(RewriteCommand("> open example.com/a"), .open(URL(string: "https://example.com/a")!))
        XCTAssertNil(RewriteCommand("> focus soon"))
        XCTAssertNil(RewriteCommand("> open the pod bay doors"))
        XCTAssertNil(RewriteCommand("> translate to French"))
        XCTAssertNil(RewriteCommand("make it shorter"))
    }

    func testCommandDigitIsAHistoryShortcut() throws {
        XCTAssertEqual(NotchPanel.clipboardHistoryIndex(for: try keyEvent("3", modifiers: [.command])), 2)
        XCTAssertNil(NotchPanel.clipboardHistoryIndex(for: try keyEvent("3", modifiers: [])))
        XCTAssertNil(NotchPanel.clipboardHistoryIndex(for: try keyEvent("0", modifiers: [.command])))
        XCTAssertNil(NotchPanel.clipboardHistoryIndex(for: try keyEvent("3", modifiers: [.command, .shift])))
    }

    private func keyEvent(_ character: String, modifiers: NSEvent.ModifierFlags) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: character,
            charactersIgnoringModifiers: character,
            isARepeat: false,
            keyCode: 0
        ))
    }
}
