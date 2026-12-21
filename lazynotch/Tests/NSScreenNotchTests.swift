import SwiftUI
import AppKit
import XCTest
@testable import lazynotch

final class NSScreenNotchTests: XCTestCase {
    func testNonNotchSizeMatchesMenuBarHeight() {
        let size = NSScreen.nonNotchSize(menuBarHeight: 25)
        XCTAssertEqual(size, CGSize(width: 224, height: 25))
    }

    func testNonNotchSizeFallsBackWhenMenuBarIsHidden() {
        let size = NSScreen.nonNotchSize(menuBarHeight: 0)
        XCTAssertEqual(size, CGSize(width: 224, height: 24))
    }

    func testHeaderSpriteFitScaleShrinksBelowReferenceHeightOnNonNotchScreens() {
        XCTAssertEqual(
            NotchContentView.headerSpriteFitScale(notchHeight: 34, screenHasNotch: false),
            34.0 / 38.0,
            accuracy: 0.0001
        )
    }

    func testHeaderSpriteFitScaleFloorsAtMinimumForShortMenuBars() {
        XCTAssertEqual(NotchContentView.headerSpriteFitScale(notchHeight: 24, screenHasNotch: false), 0.8)
    }

    func testHeaderSpriteFitScaleNeverExceedsOne() {
        XCTAssertEqual(NotchContentView.headerSpriteFitScale(notchHeight: 50, screenHasNotch: false), 1)
    }

    func testHeaderSpriteFitScaleIsUnchangedOnNotchedScreens() {
        XCTAssertEqual(NotchContentView.headerSpriteFitScale(notchHeight: 35, screenHasNotch: true), 1)
    }
}

final class NotchDepthSnapTests: XCTestCase {
    func testDepthRoundsUpToAWholeDevicePixel() {
        XCTAssertEqual(NSScreen.snappedUp(32.27, scale: 2), 32.5, accuracy: 0.0001)
        XCTAssertEqual(NSScreen.snappedUp(32, scale: 2), 32, accuracy: 0.0001)
        XCTAssertEqual(NSScreen.snappedUp(32.27, scale: 1), 33, accuracy: 0.0001)
    }
}

final class SystemNotchShapeFitTests: XCTestCase {
    func testFillsTheRectHeightExactlyWithoutASquash() {
        let curve = CGMutablePath()
        curve.move(to: CGPoint(x: 0, y: 0))
        curve.addLine(to: CGPoint(x: 0, y: 32.27))
        curve.addLine(to: CGPoint(x: 185, y: 32.27))
        curve.addLine(to: CGPoint(x: 185, y: 0))
        curve.closeSubpath()
        let rect = CGRect(x: 10, y: 5, width: 250, height: 32.5)
        let box = SystemNotchShape(cgPath: curve).path(in: rect).boundingRect
        XCTAssertEqual(box.minY, rect.minY, accuracy: 0.001)
        XCTAssertEqual(box.maxY, rect.maxY, accuracy: 0.001)
        XCTAssertEqual(rect.height / 32.27, 1, accuracy: 0.01)
    }
}
