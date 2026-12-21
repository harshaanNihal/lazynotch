import XCTest
@testable import lazynotch

final class UsageWordingTests: XCTestCase {
    func testPercentGainsUsed() {
        XCTAssertEqual(UsageMetrics.percentUsedText(24), "24% used")
    }

    func testAheadOfPaceReadsAsRunningOutEarly() {
        XCTAssertEqual(UsageMetrics.resetCaption("resets in 2h", isAheadOfPace: true), "resets in 2h · on pace to run out early")
        XCTAssertEqual(UsageMetrics.resetCaption("resets in 2h", isAheadOfPace: false), "resets in 2h")
    }
}
