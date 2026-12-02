import XCTest
@testable import notchi

final class SignalTests: XCTestCase {
    func testDecodesSignalWithWebLink() throws {
        let data = Data(#"{"signal":{"title":" Build done ","url":"https://example.com/run/1","level":"alert"}}"#.utf8)
        let signal = try XCTUnwrap(Signal.decode(data))
        XCTAssertEqual(signal.title, "Build done")
        XCTAssertEqual(signal.url?.host, "example.com")
        XCTAssertEqual(signal.level, .alert)
    }

    func testRejectsNonWebLinksAndEmptyTitles() {
        let fileLink = Signal.decode(Data(#"{"signal":{"title":"x","url":"file:///etc/passwd"}}"#.utf8))
        XCTAssertNotNil(fileLink)
        XCTAssertNil(fileLink?.url)
        XCTAssertNil(Signal.decode(Data(#"{"signal":{"title":"   "}}"#.utf8)))
    }

    func testHookEventsAreNotSignals() {
        XCTAssertNil(Signal.decode(Data(#"{"session_id":"s","cwd":"/","event":"Stop","status":"ok"}"#.utf8)))
    }
}
