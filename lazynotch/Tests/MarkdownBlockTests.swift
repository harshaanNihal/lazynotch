import XCTest
@testable import lazynotch

@MainActor
final class MarkdownBlockTests: XCTestCase {
    func testHeadingsAreNotShownAsHashes() {
        XCTAssertEqual(
            parseBlocks("Ready.\n## What will go live\n1. **The menu**\n### Next ###\n#tag and #2 stay"),
            [
                .paragraph("Ready."), .heading(2, "What will go live"), .orderedListItem(1, "**The menu**"),
                .heading(3, "Next"), .paragraph("#tag and #2 stay"),
            ]
        )
        XCTAssertEqual(parseBlocks("```\n# a comment\n```"), [.codeBlock("# a comment")])
    }
}
