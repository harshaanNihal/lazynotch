import CoreGraphics
import Testing
@testable import notchi

struct ThemeGalleryRowTests {
    @Test func rowsShareTheirOwnTallestCardNotTheGalleryOne() {
        let ids = ["a", "b", "c", "d", "e"]
        let heights: [String: CGFloat] = ["a": 40, "b": 56, "c": 40, "d": 40, "e": 40]
        func h(_ i: Int) -> CGFloat { ThemesSettingsView.rowBodyHeight(index: i, ids: ids, heights: heights) }
        #expect(h(0) == 56 && h(1) == 56)
        #expect(h(2) == 40 && h(3) == 40)
        #expect(h(4) == 40)
    }

    @Test func unmeasuredCardsAddNothing() {
        #expect(ThemesSettingsView.rowBodyHeight(index: 1, ids: ["a", "b"], heights: [:]) == 0)
    }
}
