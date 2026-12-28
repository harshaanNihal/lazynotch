import XCTest
@testable import lazynotch

@MainActor
final class EarLabelLayoutTests: XCTestCase {
    private func growth(count: Int? = nil, percent: Int? = nil, ringHalf: CGFloat = 9) -> CGFloat {
        EarLayout.labelGrowth(
            count: count, percentText: percent.map(EarLayout.percentText), sideWidth: 44, closedTop: 6, closedBottom: 14,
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

    /// The drawn black's straight side is `closedTop` inside the frame (CN1): the percent must keep its inset from it, even at "100%".
    func testPercentKeepsItsInsetFromTheDrawnEdgeEvenAtOneHundred() {
        let grown = growth(percent: 100)
        XCTAssertLessThanOrEqual(grown, EarLayout.maxLabelGrowth)
        let room = EarLayout.outerRoom(sideWidth: 44, closedTop: 6, closedBottom: 14, iconOffset: 17, iconHalf: 9)
        let width = EarLayout.labelWidth(EarLayout.percentText(100), size: EarLayout.percentSize)
        XCTAssertGreaterThanOrEqual(room + grown - EarLayout.labelGap - width, EarLayout.labelEdgeInset)
    }

    func testOuterRoomCountsFromTheDrawnSideNotTheFrame() {
        XCTAssertEqual(EarLayout.outerRoom(sideWidth: 44, closedTop: 6, closedBottom: 14, iconOffset: 15, iconHalf: 7.5), 7.5)
    }

    func testRollCallGrowsItsEarAndStacksOutsideTheCount() {
        let reach = RollCallDots.reach(others: 3)
        XCTAssertEqual(reach, RollCallDots.firstOffset + 2 * RollCallDots.pitch + RollCallDots.dotSize / 2)
        let dotsOnly = EarLayout.labelGrowth(count: nil, percentText: nil, dotsReach: reach, sideWidth: 44, closedTop: 6, closedBottom: 14, spriteOffset: 15, ringOffset: 17, ringHalf: 9)
        let withCount = EarLayout.labelGrowth(count: 2, percentText: nil, dotsReach: reach, sideWidth: 44, closedTop: 6, closedBottom: 14, spriteOffset: 15, ringOffset: 17, ringHalf: 9)
        XCTAssertGreaterThan(dotsOnly, 0)
        XCTAssertGreaterThan(withCount, dotsOnly)
        XCTAssertLessThanOrEqual(withCount, EarLayout.maxLabelGrowth)
        XCTAssertEqual(RollCallDots.reach(others: 0), 0)
        XCTAssertGreaterThan(RollCallDots.reach(others: 9), RollCallDots.reach(others: 3) - 1)
    }

    func testCountAndPercentShareOneSizeAndTheReadoutSitsOnTheLabelRole() {
        XCTAssertEqual(EarLayout.countSize, EarLayout.percentSize)
        XCTAssertEqual(EarLayout.readoutSize, 11)
    }

    func testPercentageStepsAsideWhileAReadoutShows() {
        XCTAssertNil(EarLayout.visiblePercent(42, readoutShowing: true))
        XCTAssertEqual(EarLayout.visiblePercent(42, readoutShowing: false), 42)
        XCTAssertEqual(growth(percent: EarLayout.visiblePercent(100, readoutShowing: true)), 0)
    }
}

@MainActor
final class EarStatusGapTests: XCTestCase {
    /// The done/failed word sits as close to the ring as the percentage does, not `innerInset` into the grown black.
    func testStatusWordKeepsThePercentagesGapToTheRing() {
        let room = EarLayout.outerRoom(sideWidth: 44, closedTop: 6, closedBottom: 14, iconOffset: 17, iconHalf: 9)
        let wordStart = EarLayout.innerInset - EarLayout.statusPull(room: room)
        XCTAssertEqual(room + wordStart, EarLayout.labelGap, accuracy: 0.01)
    }

    /// The group of other agents is wider than an ear: the ear grows until the group keeps the same edge inset as a label.
    @MainActor
    func testTheOtherAgentsStayInsideTheBlack() {
        let growth = EarLayout.labelGrowth(
            count: nil, percentText: nil, showsOthers: true, sideWidth: 44, closedTop: 6, closedBottom: 14, spriteOffset: 15, ringOffset: 17, ringHalf: 9
        )
        let room = EarLayout.outerRoom(
            sideWidth: 44, closedTop: 6, closedBottom: 14, iconOffset: 17 + EarAgentGrid.shift, iconHalf: EarAgentGrid.width / 2
        )
        XCTAssertGreaterThanOrEqual(room + growth, EarLayout.labelEdgeInset)
    }
}
