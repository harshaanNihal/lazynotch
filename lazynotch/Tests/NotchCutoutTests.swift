import XCTest
import SwiftUI
@testable import lazynotch

/// The hardware notch hides every pixel inside its cutout, so the lines and the glow show on the outside of the band's
/// edge, and the band never grows to make room. These use a made-up band, never a real screen.
final class NotchCutoutTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1000, height: 800)
    /// The closed band in screen-local points, y up.
    private let band = CGRect(x: 340, y: 768, width: 320, height: 32)
    private let shape = NotchShape(topCornerRadius: 6, bottomCornerRadius: 14)

    func testGlowMaskKeepsTheLightOffTheBandAndOnItsOutside() {
        let mask = EdgeGlowGeometry.outsideBand(band, shape: shape, bounds: screen)
        XCTAssertFalse(mask.contains(CGPoint(x: band.midX, y: band.midY), using: .evenOdd), "inside the band")
        XCTAssertFalse(mask.contains(CGPoint(x: band.midX, y: band.minY + 0.5), using: .evenOdd), "just inside the bottom edge")
        XCTAssertTrue(mask.contains(CGPoint(x: band.midX, y: band.minY - 0.5), using: .evenOdd), "just below the bottom edge")
        XCTAssertTrue(mask.contains(CGPoint(x: band.minX - 0.5, y: band.midY), using: .evenOdd), "just left of the band")
        XCTAssertTrue(mask.contains(CGPoint(x: 20, y: 20), using: .evenOdd), "the screen edges keep their light")
    }

    func testGlowRunsOnTheBandsExactEdge() {
        let halves = EdgeGlowGeometry.closedShapeHalves(band, shape: shape)
        XCTAssertEqual(halves.count, 2)
        // Both runs leave from the middle of the band's lower edge, not a gap below it.
        XCTAssertEqual(halves[0][0].y, band.minY, accuracy: 0.01)
        XCTAssertEqual(halves[0][0].x, band.midX, accuracy: 0.01)
        // Nothing strays below the bottom edge or out past the sides.
        for point in halves.flatMap({ $0 }) {
            XCTAssertGreaterThanOrEqual(point.y, band.minY - 0.01)
            XCTAssertGreaterThanOrEqual(point.x, band.minX - EdgeGlowGeometry.notchReach - 0.01)
        }
    }

    func testLineKeepsOnlyTheHalfOutsideTheBand() {
        // SwiftUI's own coordinates: y down, the band's bottom edge at maxY.
        let rect = CGRect(x: 0, y: 0, width: 320, height: 32)
        let outside = OutsideOf(shape: AnyShape(shape)).path(in: rect)
        XCTAssertFalse(outside.contains(CGPoint(x: 160, y: 31.5), eoFill: true), "just inside the bottom edge")
        XCTAssertTrue(outside.contains(CGPoint(x: 160, y: 33), eoFill: true), "the visible hairline below it")
        XCTAssertTrue(outside.contains(CGPoint(x: -1, y: 16), eoFill: true), "outside the left ear")
        let stroke = UsageLineOutline(shape: AnyShape(shape)).path(in: rect).boundingRect
        // The outline runs on the edge, so half of a stroke centred on it lands in the kept area.
        XCTAssertEqual(stroke.maxY, rect.maxY, accuracy: 0.001)
    }
}
