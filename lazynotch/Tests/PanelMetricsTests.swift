import XCTest
@testable import lazynotch

final class PanelMetricsTests: XCTestCase {
    func testContentInsetIs22AtStandardScale() {
        XCTAssertEqual(PanelMetrics.contentInset(panelScale: 1), 22)
    }

    func testContentInsetScalesWithPanelScale() {
        XCTAssertEqual(PanelMetrics.contentInset(panelScale: 1.25), 27.5, accuracy: 0.0001)
    }
}
