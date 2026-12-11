import XCTest
@testable import notchi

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
