import XCTest
@testable import lazynotch

final class CollapsedRingLabelTests: XCTestCase {
    private func label(_ projected: Int?, toReset: Int?, percent: Int = 62) -> String {
        CollapsedRingLabel.text(percent: percent, minutesLeftProjected: projected, minutesToReset: toReset)
    }

    func testRunsOutBeforeResetShowsMinutes() {
        XCTAssertEqual(label(25, toReset: 120), "25m")
    }

    func testRunsOutAfterResetShowsPercent() {
        XCTAssertEqual(label(150, toReset: 120), "62%")
    }

    func testRunOutExactlyAtResetShowsPercent() {
        XCTAssertEqual(label(120, toReset: 120), "62%")
    }

    func testNilProjectionShowsPercent() {
        XCTAssertEqual(label(nil, toReset: 120), "62%")
    }

    func testUnknownResetShowsPercent() {
        XCTAssertEqual(label(25, toReset: nil), "62%")
    }

    func testAfterResetShowsPercent() {
        XCTAssertEqual(label(25, toReset: 0), "62%")
        XCTAssertEqual(label(25, toReset: -5), "62%")
    }

    func testMinutesFormattingAroundTheHour() {
        XCTAssertEqual(CollapsedRingLabel.minutesText(59), "59m")
        XCTAssertEqual(CollapsedRingLabel.minutesText(60), "1h")
        XCTAssertEqual(CollapsedRingLabel.minutesText(70), "1h")
        XCTAssertEqual(CollapsedRingLabel.minutesText(0), "0m")
    }

    func testRunOutMinutesIsNilWhenPaceEasesOrResetPasses() {
        XCTAssertEqual(CollapsedRingLabel.runOutMinutes(minutesLeftProjected: 25, minutesToReset: 120), 25)
        XCTAssertNil(CollapsedRingLabel.runOutMinutes(minutesLeftProjected: 200, minutesToReset: 120))
        XCTAssertNil(CollapsedRingLabel.runOutMinutes(minutesLeftProjected: 25, minutesToReset: 0))
    }
}
