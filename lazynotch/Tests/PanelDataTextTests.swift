import XCTest
import SwiftUI
@testable import lazynotch

final class PanelDataTextTests: XCTestCase {
    private let withData = ThemeTypography(design: .default, customFamily: "Chakra Petch", dataFamily: "Azeret Mono")

    func testNumeralsTakeTheDataFaceAndWordsKeepThePackFace() {
        let runs = withData.textRuns("now · 13:37")
        XCTAssertEqual(runs.map(\.text), ["now · ", "13:37"])
        XCTAssertEqual(runs.map(\.isData), [false, true])
        XCTAssertEqual(withData.textRuns("15 Nov").map(\.text), ["15 ", "Nov"])
        XCTAssertEqual(withData.textRuns("Today so far").map(\.isData), [false])
    }

    func testPackWithoutDataFaceIsOneRun() {
        let plain = ThemeTypography(design: .monospaced, customFamily: nil)
        XCTAssertEqual(plain.textRuns("now · 13:37").count, 1)
    }

    func testRunsReassembleTheText() {
        let text = "Session resets in 2h · 4 left"
        XCTAssertEqual(withData.textRuns(text).map(\.text).joined(), text)
    }
}
