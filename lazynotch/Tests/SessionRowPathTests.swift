import XCTest
@testable import lazynotch

final class SessionRowPathTests: XCTestCase {
    func testSplitsOffTheFileName() {
        let parts = SessionRowView.splitFileName("Editing ~/workspace/lazynotch/NotchShape.swift")
        XCTAssertEqual(parts?.head, "Editing ~/workspace/lazynotch/")
        XCTAssertEqual(parts?.file, "NotchShape.swift")
    }

    func testNoSplitWithoutAFileName() {
        XCTAssertNil(SessionRowView.splitFileName("Last: Read"))
        XCTAssertNil(SessionRowView.splitFileName("Running ~/dir/"))
        XCTAssertNil(SessionRowView.splitFileName("Reading ~/a/b c.txt"))
    }

    func testSplitsTheVerbFromTheMachineText() {
        let parts = SessionRowView.splitVerb("Editing ~/a/File.swift")
        XCTAssertEqual(parts?.verb, "Editing ")
        XCTAssertEqual(parts?.rest, "~/a/File.swift")
        XCTAssertEqual(SessionRowView.splitVerb("Last: Read")?.rest, "Read")
        XCTAssertNil(SessionRowView.splitVerb("npm test"))
        XCTAssertNil(SessionRowView.splitVerb("Editing "))
    }
}
