import XCTest
@testable import lazynotch

final class ClipsLayoutTests: XCTestCase {
    private func freshDefaults() -> UserDefaults {
        let suite = "ClipsLayoutTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return defaults
    }

    func testDefaultsToList() {
        XCTAssertEqual(AppSettings.clipsLayout(in: freshDefaults()), .list)
    }

    func testChoicePersists() {
        let defaults = freshDefaults()
        AppSettings.setClipsLayout(.grid, in: defaults)
        XCTAssertEqual(AppSettings.clipsLayout(in: defaults), .grid)
        AppSettings.setClipsLayout(.list, in: defaults)
        XCTAssertEqual(AppSettings.clipsLayout(in: defaults), .list)
    }

    func testUnknownStoredValueFallsBackToList() {
        let defaults = freshDefaults()
        defaults.set("carousel", forKey: AppSettings.clipsLayoutKey)
        XCTAssertEqual(AppSettings.clipsLayout(in: defaults), .list)
    }
}
