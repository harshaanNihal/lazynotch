import SwiftUI
import XCTest
@testable import lazynotch

/// The dismiss button and the token count share the row's trailing edge, so only one of them may be drawn.
@MainActor
final class SessionRowDismissTests: XCTestCase {
    // Half of the standard window and half of the extended one: the same bar, a different count.
    private let halfStandard = 100_000
    private let halfExtended = 500_000

    func testHoverSwapsTheCountForTheButton() throws {
        XCTAssertEqual(try trailingEdge(tokens: halfStandard), try trailingEdge(tokens: halfStandard), "renders must repeat")
        XCTAssertNotEqual(try trailingEdge(tokens: halfStandard), try trailingEdge(tokens: halfExtended))
        XCTAssertEqual(try trailingEdge(tokens: halfStandard, isHovered: true), try trailingEdge(tokens: halfExtended, isHovered: true))
    }

    func testTheLastOpenedSessionShowsItsCountNotTheButton() throws {
        XCTAssertNotEqual(try trailingEdge(tokens: halfStandard, isSelected: true), try trailingEdge(tokens: halfExtended, isSelected: true))
        XCTAssertNotEqual(try trailingEdge(tokens: halfStandard, isSelected: true), try trailingEdge(tokens: halfStandard, isHovered: true))
    }

    /// The last 40 pt of the row: past the creature, which draws from the clock.
    private func trailingEdge(tokens: Int, isSelected: Bool = false, isHovered: Bool = false) throws -> Data {
        let session = SessionData(sessionId: "row", provider: .claude, cwd: "/tmp/notchi")
        session.updateContextTokens(tokens)
        let row = SessionRowView(
            session: session, title: "notchi", isSelected: isSelected, isHovered: isHovered,
            onTap: {}, onHover: { _ in }, onDelete: {}
        )
        let renderer = ImageRenderer(content: row.frame(width: 360).background(Color.black).environment(\.isAnimationPaused, true))
        let image = try XCTUnwrap(renderer.cgImage)
        let edge = try XCTUnwrap(image.cropping(to: CGRect(x: image.width - 40, y: 0, width: 40, height: image.height)))
        return try XCTUnwrap(NSBitmapImageRep(cgImage: edge).representation(using: .png, properties: [:]))
    }
}
