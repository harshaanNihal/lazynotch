import XCTest
@testable import lazynotch

@MainActor
final class RewriteScreensPolishTests: XCTestCase {
    func testChipTitlesAreCappedWithAnEllipsis() {
        XCTAssertEqual(RewriteChip.clipped("Friendlier"), "Friendlier")
        let clipped = RewriteChip.clipped(String(repeating: "a", count: 40))
        XCTAssertEqual(clipped.count, RewriteChip.maxTitleLength)
        XCTAssertTrue(clipped.hasSuffix("…"))
    }

    func testHintListsVerbsAndUsageListsArguments() {
        XCTAssertTrue(RewriteCommand.hint(canDispatch: true).contains("> focus"))
        XCTAssertFalse(RewriteCommand.hint(canDispatch: true).contains("<"))
        XCTAssertTrue(RewriteCommand.usage(canDispatch: true).contains("> agent <task>"))
        XCTAssertFalse(RewriteCommand.usage(canDispatch: false).contains("agent"))
    }

    func testOversizedSourceKeepsItsFullLength() {
        let store = AskStore(runner: { _ in "" })
        store.setSource(String(repeating: "x", count: AskStore.maxSourceLength + 500))
        XCTAssertEqual(store.sourceText.count, AskStore.maxSourceLength)
        XCTAssertEqual(store.sourceFullLength, AskStore.maxSourceLength + 500)
    }

    func testClipsGroupByCalendarDay() {
        let cal = Calendar.current
        let day = cal.startOfDay(for: Date(timeIntervalSince1970: 1_800_000_000))
        func clip(_ name: String, _ date: Date) -> Clip { Clip(url: URL(fileURLWithPath: "/tmp/\(name)"), name: name, createdAt: date) }
        let groups = ClipsView.days(of: [
            clip("a", day.addingTimeInterval(7200)), clip("b", day.addingTimeInterval(60)),
            clip("c", day.addingTimeInterval(-3600)),
        ])
        XCTAssertEqual(groups.map(\.clips.count), [2, 1])
    }
}

@MainActor
final class RewriteScreensPolishPartTwoTests: XCTestCase {
    func testPastedParagraphBecomesTheSourceAndEmptiesTheField() {
        let store = AskStore(runner: { _ in "" })
        store.instruction = "line one\nline two"
        XCTAssertTrue(store.absorbPastedSource())
        XCTAssertEqual(store.sourceText, "line one\nline two")
        XCTAssertEqual(store.instruction, "")
    }

    func testLongPasteBecomesTheSourceButAShortQuestionDoesNot() {
        let store = AskStore(runner: { _ in "" })
        store.instruction = "make it friendlier"
        XCTAssertFalse(store.absorbPastedSource())
        XCTAssertEqual(store.instruction, "make it friendlier")
        store.instruction = String(repeating: "a", count: AskStore.pastedSourceThreshold + 1)
        XCTAssertTrue(store.absorbPastedSource())
    }

    func testPasteIsLeftAloneOnceThereIsASource() {
        let store = AskStore(runner: { _ in "" })
        store.setSource("existing")
        store.instruction = "a\nb"
        XCTAssertFalse(store.absorbPastedSource())
        XCTAssertEqual(store.instruction, "a\nb")
    }

    private func image(gray: CGFloat) -> NSImage {
        let image = NSImage(size: NSSize(width: 32, height: 32))
        image.lockFocus()
        NSColor(white: gray, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: 32, height: 32).fill()
        image.unlockFocus()
        return image
    }

    func testLuminanceGateSeparatesDarkFromLightCaptures() {
        XCTAssertLessThan(ClipThumbnailCache.meanLuminance(of: image(gray: 0.05)), ClipThumbnailCache.darkThreshold)
        XCTAssertGreaterThan(ClipThumbnailCache.meanLuminance(of: image(gray: 0.9)), ClipThumbnailCache.darkThreshold)
    }

    func testUnhideRestoresAClipInDateOrder() {
        let store = ClipStore()
        func clip(_ name: String, _ t: Double) -> Clip { Clip(url: URL(fileURLWithPath: "/tmp/\(name)"), name: name, createdAt: Date(timeIntervalSince1970: t)) }
        let a = clip("a", 300), b = clip("b", 200), c = clip("c", 100)
        store.applyQueryResults([a, b, c], isInitialGather: true)
        store.hide(b)
        XCTAssertEqual(store.clips.map(\.name), ["a", "c"])
        store.unhide(b)
        XCTAssertEqual(store.clips.map(\.name), ["a", "b", "c"])
    }
}
