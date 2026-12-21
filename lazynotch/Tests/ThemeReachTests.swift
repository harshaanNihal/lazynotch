import XCTest
@testable import lazynotch

final class ThemeReachTests: XCTestCase {
    func testFontOverrideMakesHeadlinesFollow() {
        let resolved = ResolvedTheme.resolve(pack: .night, overrides: ThemeOverrides(fontDesign: .monospaced))
        XCTAssertTrue(resolved.typography.headlineFollowsPack)
        XCTAssertFalse(ResolvedTheme.resolve(pack: .night, overrides: ThemeOverrides()).typography.headlineFollowsPack)
    }
}
