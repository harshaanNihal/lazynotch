import XCTest
@testable import notchi

final class ToolStatusGlyphTests: XCTestCase {
    func testStatusMapsToShape() {
        XCTAssertEqual(ToolStatusGlyph(.running), .dot)
        XCTAssertEqual(ToolStatusGlyph(.success), .tick)
        XCTAssertEqual(ToolStatusGlyph(.error), .cross)
    }
}
