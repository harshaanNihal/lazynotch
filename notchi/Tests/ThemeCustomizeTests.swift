import XCTest
@testable import notchi

final class ThemeCustomizeTests: XCTestCase {
    func testOverrideWinsAndNilFollowsPack() {
        let pack = ThemePack.night
        var overrides = ThemeOverrides()
        XCTAssertEqual(ThemeCustomizeTests.resolve(pack, overrides).motion, pack.motion)
        XCTAssertEqual(ThemeCustomizeTests.resolve(pack, overrides).corners, pack.corners)

        overrides.motion = .still
        overrides.corners = .square
        overrides.glow = .bright
        overrides.avatar = .monogram
        let resolved = ThemeCustomizeTests.resolve(pack, overrides)
        XCTAssertEqual(resolved.motion, .still)
        XCTAssertEqual(resolved.corners, .square)
        XCTAssertEqual(resolved.glow, .bright)
        XCTAssertEqual(resolved.avatar, .monogram)

        overrides.motion = nil
        XCTAssertEqual(ThemeCustomizeTests.resolve(pack, overrides).motion, pack.motion)
    }

    private static func resolve(_ pack: ThemePack, _ overrides: ThemeOverrides) -> ResolvedTheme {
        ResolvedTheme.resolve(pack: pack, overrides: overrides)
    }
}
