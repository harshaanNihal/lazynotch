import XCTest
import SwiftUI
@testable import notchi

/// The hardware notch hides every pixel inside its cutout. These use a made-up cutout, never a real screen.
final class NotchCutoutTests: XCTestCase {
    private let screen = CGSize(width: 1000, height: 800)
    /// The cutout in screen-local points, y up.
    private let cutout = CGRect(x: 400, y: 768, width: 200, height: 32)
    private let shape = NotchShape(topCornerRadius: 6, bottomCornerRadius: 14)
    private let distance = EdgeGlowGeometry.outset(thickness: 1)

    /// The cutout's own drawn shape in screen-local points, y up.
    private var cutoutPath: CGPath {
        let local = shape.path(in: CGRect(origin: .zero, size: cutout.size)).cgPath
        var flip = CGAffineTransform(translationX: cutout.minX, y: cutout.maxY).scaledBy(x: 1, y: -1)
        return local.copy(using: &flip) ?? local
    }

    /// Whether any visible-stroke pixel lands inside the cutout, below the corner flare where the light meets the screen edge.
    private func strokeEntersCutout(_ halves: [[CGPoint]], strokeWidth: CGFloat) -> Bool {
        let stroked = EdgeGlowGeometry.path(halves).copy(strokingWithWidth: strokeWidth, lineCap: .butt, lineJoin: .round, miterLimit: 2)
        let inside = cutoutPath
        var y = cutout.minY
        while y < cutout.maxY - EdgeGlowGeometry.outsetTaper {
            var x = cutout.minX
            while x <= cutout.maxX {
                let point = CGPoint(x: x, y: y)
                if inside.contains(point), stroked.contains(point) { return true }
                x += 1
            }
            y += 1
        }
        return false
    }

    func testGlowAroundTheBareNotchSitsOutsideTheCutout() {
        let halves = EdgeGlowGeometry.closedShapeHalves(cutout, shape: shape, outset: distance)
        XCTAssertFalse(strokeEntersCutout(halves, strokeWidth: 2 * (distance - 0.75)))
        // Without the outset the same stroke does enter it, so the check bites.
        let flat = EdgeGlowGeometry.closedShapeHalves(cutout, shape: shape)
        XCTAssertTrue(strokeEntersCutout(flat, strokeWidth: 2 * (distance - 0.75)))
    }

    func testGlowAroundTheBandWithEarsAndTheIslandSitsOutsideTheCutout() {
        let rim = IslandProgressLine.rim(scale: 2)
        let band = CGRect(x: 340, y: cutout.minY - rim, width: 320, height: cutout.height + rim)
        let island = CGRect(x: 300, y: cutout.minY - 40, width: 400, height: cutout.height + 40)
        for rect in [band, island] {
            let halves = EdgeGlowGeometry.closedShapeHalves(rect, shape: shape, outset: distance)
            XCTAssertFalse(strokeEntersCutout(halves, strokeWidth: 2 * (distance - 0.75)))
        }
    }

    func testGlowAlongTheRealOutlineSitsOutsideTheCutout() throws {
        let outline = NSBezierPath()
        outline.move(to: .zero)
        for point in [(1000, 0), (1000, 800), (600, 800), (600, 768), (400, 768), (400, 800), (0, 800)] {
            outline.line(to: CGPoint(x: point.0, y: point.1))
        }
        outline.close()
        let halves = try XCTUnwrap(EdgeGlowGeometry.halves(.notch, outline: outline, size: screen, barHeight: cutout.height, outset: distance))
        XCTAssertFalse(strokeEntersCutout(halves, strokeWidth: 2 * (distance - 0.75)))
    }

    func testTheRimHoldsEveryLineBelowTheCutout() {
        for scale in [1.0, 2.0, 3.0] as [CGFloat] {
            let rim = IslandProgressLine.rim(scale: scale)
            // The visible part of each line is its width up from the band's bottom edge.
            XCTAssertGreaterThanOrEqual(rim, IslandProgressLine.lineWidth * 2)
            XCTAssertGreaterThanOrEqual(rim, UsageLineView.lineWidth)
            XCTAssertEqual((rim * scale).rounded(), rim * scale, accuracy: 0.0001)
        }
    }

    func testOnlyThePanelScreenKeepsTheGlowOnItsEdgeWhileOpen() {
        XCTAssertTrue(EdgeGlowController.keepsOnEdge(panelIsOpen: true, isPanelScreen: true))
        XCTAssertFalse(EdgeGlowController.keepsOnEdge(panelIsOpen: true, isPanelScreen: false))
        XCTAssertFalse(EdgeGlowController.keepsOnEdge(panelIsOpen: false, isPanelScreen: true))
    }
}
