import XCTest
@testable import notchi

final class ThemeReachTests: XCTestCase {
    func testFontOverrideMakesHeadlinesFollow() {
        let resolved = ResolvedTheme.resolve(pack: .night, overrides: ThemeOverrides(fontDesign: .monospaced))
        XCTAssertTrue(resolved.typography.headlineFollowsPack)
        XCTAssertFalse(ResolvedTheme.resolve(pack: .night, overrides: ThemeOverrides()).typography.headlineFollowsPack)
    }
}
