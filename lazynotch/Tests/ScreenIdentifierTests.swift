import XCTest
@testable import lazynotch

final class ScreenIdentifierTests: XCTestCase {
    private func saved(id: CGDirectDisplayID?, name: String) throws -> ScreenIdentifier {
        let idJSON = id.map { "\"displayID\":\($0)," } ?? ""
        return try JSONDecoder().decode(ScreenIdentifier.self, from: Data("{\(idJSON)\"localizedName\":\"\(name)\"}".utf8))
    }

    func testIdenticalMonitorsMatchBySavedIDNotByName() throws {
        let screens: [(id: CGDirectDisplayID?, name: String)] = [(11, "DELL U2720Q"), (22, "DELL U2720Q")]
        XCTAssertEqual(try saved(id: 22, name: "DELL U2720Q").matchIndex(in: screens), 1)
        XCTAssertEqual(try saved(id: 11, name: "DELL U2720Q").matchIndex(in: screens), 0)
    }

    func testNameIsOnlyTheFallbackWhenNoScreenHasTheID() throws {
        let screens: [(id: CGDirectDisplayID?, name: String)] = [(11, "Built-in"), (22, "LG HDR")]
        XCTAssertEqual(try saved(id: 99, name: "LG HDR").matchIndex(in: screens), 1)
        XCTAssertEqual(try saved(id: nil, name: "LG HDR").matchIndex(in: screens), 1)
        XCTAssertNil(try saved(id: 99, name: "Gone").matchIndex(in: screens))
    }
}
