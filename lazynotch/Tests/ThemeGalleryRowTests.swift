import XCTest
@testable import lazynotch

final class ThemeGalleryRowTests: XCTestCase {
    func testRowsShareTheirOwnTallestCardNotTheGalleryOne() {
        let ids = ["a", "b", "c", "d", "e"]
        let heights: [String: CGFloat] = ["a": 40, "b": 56, "c": 40, "d": 40, "e": 40]
        func h(_ i: Int) -> CGFloat { ThemesSettingsView.rowBodyHeight(index: i, ids: ids, heights: heights) }
        XCTAssertEqual(h(0), 56)
        XCTAssertEqual(h(1), 56)
        XCTAssertEqual(h(2), 40)
        XCTAssertEqual(h(3), 40)
        XCTAssertEqual(h(4), 40)
    }

    func testUnmeasuredCardsAddNothing() {
        XCTAssertEqual(ThemesSettingsView.rowBodyHeight(index: 1, ids: ["a", "b"], heights: [:]), 0)
    }
}
