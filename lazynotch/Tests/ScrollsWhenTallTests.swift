import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ScrollsWhenTallTests: XCTestCase {
    private final class Box { var height: CGFloat = 0 }

    /// Hosts a feed stand-in above the wrapped content in a fixed-height panel; returns the wrapper's laid-out height.
    private func wrapperHeight(contentHeight: CGFloat, panelHeight: CGFloat) -> CGFloat {
        let box = Box()
        let root = VStack(alignment: .leading, spacing: 0) {
            Color.clear.frame(height: 20)
            ScrollsWhenTall { Color.red.frame(height: contentHeight) }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { box.height = $0 }
                .layoutPriority(1)
        }
        .frame(width: 300, height: panelHeight, alignment: .top)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: panelHeight), styleMask: [], backing: .buffered, defer: false)
        let host = NSHostingView(rootView: root)
        window.contentView = host
        for _ in 0..<5 {
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        return box.height
    }

    func testTallContentIsBoundedByPanelSoItCanScroll() {
        XCTAssertEqual(wrapperHeight(contentHeight: 1000, panelHeight: 300), 280, accuracy: 1)
    }

    func testShortContentKeepsItsNaturalHeight() {
        XCTAssertEqual(wrapperHeight(contentHeight: 60, panelHeight: 300), 60, accuracy: 1)
    }
}
