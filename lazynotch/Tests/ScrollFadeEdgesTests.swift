import SwiftUI
import XCTest
@testable import lazynotch

final class ScrollFadeEdgesTests: XCTestCase {
    private func geometry(offset: CGFloat, content: CGFloat, container: CGFloat) -> ScrollGeometry {
        ScrollGeometry(
            contentOffset: CGPoint(x: 0, y: offset), contentSize: CGSize(width: 100, height: content),
            contentInsets: EdgeInsets(), containerSize: CGSize(width: 100, height: container)
        )
    }

    func testBottomClearanceIsBlankSpaceNotContentBelow() {
        // 200 pt viewport, last row ends at 190, 16 pt of clearance under it: everything shows, so no fade.
        let fits = geometry(offset: 0, content: 206, container: 200)
        XCTAssertTrue(ScrollFadeEdges(fits).bottom)
        XCTAssertFalse(ScrollFadeEdges(fits, bottomClearance: 16).bottom)
        // A row that really runs past the edge still fades.
        XCTAssertTrue(ScrollFadeEdges(geometry(offset: 0, content: 300, container: 200), bottomClearance: 16).bottom)
        XCTAssertFalse(ScrollFadeEdges(geometry(offset: 100, content: 300, container: 200)).bottom)
    }
}
