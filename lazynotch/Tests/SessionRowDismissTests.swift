import SwiftUI
import XCTest
@testable import lazynotch

/// The token count makes room for the dismiss button, so both can be read and neither covers the other.
@MainActor
final class SessionRowDismissTests: XCTestCase {
    // Half of the standard window and half of the extended one: the same bar, a different count.
    private let halfStandard = 100_000
    private let halfExtended = 500_000

    func testHoverMovesTheCountClearOfTheButton() throws {
        let standard = try trailingEdge(tokens: halfStandard, isHovered: true)
        XCTAssertTrue(looksSame(standard, try trailingEdge(tokens: halfStandard, isHovered: true)), "renders must repeat")
        XCTAssertTrue(looksSame(standard, try trailingEdge(tokens: halfExtended, isHovered: true)), "the count runs under the button")
        XCTAssertFalse(looksSame(try beforeTheButton(tokens: halfStandard, isHovered: true), try beforeTheButton(tokens: halfExtended, isHovered: true)), "the count is gone")
    }

    func testTheLastOpenedSessionShowsItsCountNotTheButton() throws {
        XCTAssertFalse(looksSame(try trailingEdge(tokens: halfStandard, isSelected: true), try trailingEdge(tokens: halfExtended, isSelected: true)))
        XCTAssertFalse(looksSame(try trailingEdge(tokens: halfStandard, isSelected: true), try trailingEdge(tokens: halfStandard, isHovered: true)))
    }

    /// Two renders of one row can differ by a shade or two in a pixel, so equal bytes are too much to ask.
    private func looksSame(_ a: NSBitmapImageRep, _ b: NSBitmapImageRep) -> Bool {
        guard a.pixelsWide == b.pixelsWide, a.pixelsHigh == b.pixelsHigh else { return false }
        for y in 0..<a.pixelsHigh {
            for x in 0..<a.pixelsWide {
                guard let p = a.colorAt(x: x, y: y), let q = b.colorAt(x: x, y: y) else { return false }
                let gap = max(abs(p.redComponent - q.redComponent), abs(p.greenComponent - q.greenComponent), abs(p.blueComponent - q.blueComponent))
                if gap > 4 / 255 { return false }
            }
        }
        return true
    }

    /// The row's 8 pt inset and the 24 pt button.
    private func trailingEdge(tokens: Int, isSelected: Bool = false, isHovered: Bool = false) throws -> NSBitmapImageRep {
        try render(tokens: tokens, isSelected: isSelected, isHovered: isHovered, from: 32, width: 32)
    }

    private func beforeTheButton(tokens: Int, isHovered: Bool) throws -> NSBitmapImageRep {
        try render(tokens: tokens, isSelected: false, isHovered: isHovered, from: 62, width: 30)
    }

    /// A slice measured from the row's right end: the creature on the left draws from the clock.
    private func render(tokens: Int, isSelected: Bool, isHovered: Bool, from start: Int, width: Int) throws -> NSBitmapImageRep {
        let session = SessionData(sessionId: "row", provider: .claude, cwd: "/tmp/notchi")
        session.updateContextTokens(tokens)
        let row = SessionRowView(
            session: session, title: "notchi", isSelected: isSelected, isHovered: isHovered,
            onTap: {}, onHover: { _ in }, onDelete: {}
        )
        let renderer = ImageRenderer(content: row.frame(width: 360).background(Color.black).environment(\.isAnimationPaused, true))
        let image = try XCTUnwrap(renderer.cgImage)
        let edge = try XCTUnwrap(image.cropping(to: CGRect(x: image.width - start, y: 0, width: width, height: image.height)))
        return NSBitmapImageRep(cgImage: edge)
    }
}
