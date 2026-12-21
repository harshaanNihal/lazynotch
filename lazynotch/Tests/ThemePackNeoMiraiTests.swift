import XCTest
@testable import lazynotch

@MainActor
final class ThemePackNeoMiraiTests: XCTestCase {
    func testHorizonBackdropIsOffUnderIncreaseContrast() {
        XCTAssertEqual(ThemePack.neoMirai.backdrop?.id, "neo-horizon")
        XCTAssertNil(ResolvedTheme.resolve(pack: .neoMirai, overrides: ThemeOverrides(), increaseContrast: true).backdrop)
    }
}
