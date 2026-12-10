import XCTest
@testable import notchi

@MainActor
final class EarLabelLayoutTests: XCTestCase {
    private func growth(count: Int? = nil, percent: Int? = nil, ringHalf: CGFloat = 9) -> CGFloat {
        EarLayout.labelGrowth(
            count: count, percent: percent, sideWidth: 44, closedTop: 6, closedBottom: 14,
            spriteOffset: 15, ringOffset: 17, ringHalf: ringHalf
        )
    }

    func testNothingToLabelAddsNoWidth() {
        XCTAssertEqual(growth(), 0)
    }

    func testPercentageGrowsTheEarByWhatItNeedsAndNoMore() {
        let width = EarLayout.labelWidth(EarLayout.percentText(62), size: EarLayout.percentSize)
        let room = EarLayout.outerRoom(sideWidth: 44, closedTop: 6, closedBottom: 14, iconOffset: 17, iconHalf: 9)
        XCTAssertEqual(growth(percent: 62), ceil(EarLayout.labelGap + width + EarLayout.labelEdgeInset - room))
    }

    func testWiderTextNeverNeedsLessRoom() {
        XCTAssertGreaterThanOrEqual(growth(percent: 100), growth(percent: 62))
        XCTAssertGreaterThanOrEqual(growth(count: 12), growth(count: 4))
    }

    func testDigitsAreMeasuredAsTheWidestDigit() {
        XCTAssertEqual(
            EarLayout.labelWidth("11%", size: EarLayout.percentSize),
            EarLayout.labelWidth("00%", size: EarLayout.percentSize)
        )
    }

    func testGrowthIsCapped() {
        XCTAssertLessThanOrEqual(growth(count: 1_000_000, percent: 100), EarLayout.maxLabelGrowth)
    }

    func testPercentageStepsAsideWhileAReadoutShows() {
        XCTAssertNil(EarLayout.visiblePercent(42, readoutShowing: true))
        XCTAssertEqual(EarLayout.visiblePercent(42, readoutShowing: false), 42)
        XCTAssertEqual(growth(percent: EarLayout.visiblePercent(100, readoutShowing: true)), 0)
    }
}
