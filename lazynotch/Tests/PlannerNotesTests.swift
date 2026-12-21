import XCTest
@testable import lazynotch

final class PlannerNotesTests: XCTestCase {
    func testCaptureModeNeverOpensTheRealNotesFile() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("notes-capture-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.moveItem(at: dir, to: FileManager.default.temporaryDirectory.appendingPathComponent("trash-\(UUID().uuidString)")) }

        let notes = PlannerNotes.make(captureMode: true, sampleDirectory: dir)
        notes.saveNow()

        XCTAssertFalse(notes.text.isEmpty)
        XCTAssertTrue(notes.isEditable)
        let written = try FileManager.default.subpathsOfDirectory(atPath: dir.path).filter { $0.hasSuffix("planner-notes.md") }
        XCTAssertEqual(written.count, 1, "capture notes are saved under the sample directory")
        XCTAssertFalse(notes.text.contains(NSHomeDirectory()))
    }

    func testExtractTaskFromLinePrefixesArrowAndRestoresCaret() {
        let text = "first line\ncall mom tomorrow at 5pm\nlast line"
        let caret = text.index(text.startIndex, offsetBy: 15) // inside "call mom..."

        let result = PlannerNotes.extractTaskFromLine(in: text, at: caret)

        XCTAssertEqual(result?.taskTitle, "call mom tomorrow at 5pm")
        XCTAssertEqual(result?.newText, "first line\n→ call mom tomorrow at 5pm\nlast line")
        XCTAssertEqual(
            result.map { $0.newText.distance(from: $0.newText.startIndex, to: $0.newCaret) },
            17
        )
    }

    func testExtractTaskFromLineReturnsNilForEmptyLine() {
        let text = "first line\n   \nlast line"
        let caret = text.index(text.startIndex, offsetBy: 12)

        XCTAssertNil(PlannerNotes.extractTaskFromLine(in: text, at: caret))
    }

    func testExtractTaskFromLineReturnsNilWhenAlreadyConverted() {
        let text = "→ buy milk"
        let caret = text.endIndex

        XCTAssertNil(PlannerNotes.extractTaskFromLine(in: text, at: caret))
    }

    func testLinkedLinesFindArrowLinesWithAReminderAndTheirArrowRange() {
        let text = "plan\n→ Call Sam tomorrow\n  → Ship it\n→ Unlinked\n"
        let lines = PlannerNotes.linkedLines(in: text, links: ["Call Sam tomorrow": "r1", "Ship it": "r2", "plan": "r3"])
        XCTAssertEqual(lines.map(\.reminderId), ["r1", "r2"])
        let string = text as NSString
        XCTAssertEqual(string.substring(with: lines[0].arrow), "→")
        XCTAssertEqual(string.substring(with: lines[0].line), "→ Call Sam tomorrow")
        XCTAssertEqual(string.substring(with: lines[1].arrow), "→")
        XCTAssertEqual(lines[1].title, "Ship it")
        XCTAssertTrue(PlannerNotes.linkedLines(in: text, links: [:]).isEmpty)
    }

    @MainActor
    func testLinksPersistBesideTheNotesAndDropWithTheirLine() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("notes-\(UUID().uuidString).md")
        defer {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: url.deletingPathExtension().appendingPathExtension("links.json"))
        }
        let notes = PlannerNotes(fileURL: url)
        notes.text = "→ Ship it"
        notes.link(line: "Ship it", toReminder: "r1")
        XCTAssertEqual(PlannerNotes(fileURL: url).taskLinks, ["Ship it": "r1"])
        notes.text = "gone"
        notes.saveNow()
        XCTAssertEqual(PlannerNotes(fileURL: url).taskLinks, [:])
    }

    func testWordCountSplitsOnAnyWhitespace() {
        XCTAssertEqual(PlannerNotes.wordCount(in: ""), 0)
        XCTAssertEqual(PlannerNotes.wordCount(in: "  \n\t "), 0)
        XCTAssertEqual(PlannerNotes.wordCount(in: "one"), 1)
        XCTAssertEqual(PlannerNotes.wordCount(in: "buy milk\n\n  call   Sam\tnow "), 5)
    }

    @MainActor
    func testUnreadableNotesAreReportedAndNotEditable() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("notes-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("planner-notes.md")

        XCTAssertTrue(PlannerNotes(fileURL: url).isEditable, "a missing file is a fresh start")

        try Data([0x66, 0x6F, 0xFF, 0xFE, 0x6F]).write(to: url)
        let notes = PlannerNotes(fileURL: url)
        XCTAssertTrue(notes.notesUnreadable)
        XCTAssertFalse(notes.isEditable)
    }

    @MainActor
    func testUnreadableNotesAreNeverOverwritten() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("notes-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("planner-notes.md")
        let invalidUTF8 = Data([0x66, 0x6F, 0xFF, 0xFE, 0x6F])
        try invalidUTF8.write(to: url)

        let notes = PlannerNotes(fileURL: url)
        notes.text = "typed after the failed read"
        notes.saveNow()

        XCTAssertEqual(try Data(contentsOf: url), invalidUTF8)
    }

    @MainActor
    func testUndecodableLinksAreNeverOverwritten() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("notes-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("planner-notes.md")
        let linksURL = directory.appendingPathComponent("planner-notes.links.json")
        let garbage = Data("not json".utf8)
        try garbage.write(to: linksURL)

        let notes = PlannerNotes(fileURL: url)
        notes.link(line: "Ship it", toReminder: "r1")

        XCTAssertEqual(try Data(contentsOf: linksURL), garbage)
    }
}

@MainActor final class SendLineToAgentTests: XCTestCase {
    func testMarkerIsInsertedAndMarkedLinesAreRefused() {
        let text = "a\nfix the bug\nb"
        let caret = text.index(text.startIndex, offsetBy: 4)
        let result = PlannerNotes.extractTaskFromLine(in: text, at: caret, marker: "⇢ ")
        XCTAssertEqual(result?.newText, "a\n⇢ fix the bug\nb")
        XCTAssertEqual(result?.taskTitle, "fix the bug")
        XCTAssertNil(PlannerNotes.extractTaskFromLine(in: "⇢ fix", at: text.startIndex, marker: "⇢ "))
        XCTAssertNil(PlannerNotes.extractTaskFromLine(in: "⇢ fix", at: text.startIndex))
    }

    func testBlockReason() {
        func reason(show: Bool = true, backend: Bool = true, key: String? = "k", excluded: Set<String> = [], dir: Bool = true, sending: Bool = false) -> String? {
            DispatchStore.lineBlockReason(showDispatch: show, backendAvailable: backend, accountKey: key, excludedKeys: excluded, hasDirectory: dir, isSending: sending)
        }
        XCTAssertNil(reason())
        XCTAssertNotNil(reason(show: false))
        XCTAssertNotNil(reason(backend: false))
        XCTAssertNotNil(reason(key: nil))
        XCTAssertNotNil(reason(excluded: ["k"]))
        XCTAssertNotNil(reason(dir: false))
        XCTAssertNotNil(reason(sending: true))
    }
}
