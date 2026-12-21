import XCTest
@testable import lazynotch

final class UsageWindowTests: XCTestCase {
    private func window(
        _ source: AgentProvider, _ title: String, _ percent: Double, stale: Bool = false
    ) -> UsageWindow {
        UsageWindow(
            source: source, title: title, isWeekly: title == "Weekly",
            period: QuotaPeriod(utilization: percent, resetDate: Date().addingTimeInterval(7200)), isStale: stale)
    }

    func testWeeklyWindowBeatsSessionWindowWhenFuller() {
        let picked = UsageWindow.tightest(
            [window(.claude, "Session", 10), window(.claude, "Weekly", 95)], preferring: .claude)
        XCTAssertEqual(picked?.title, "Weekly")
    }

    func testStaleWindowIsIgnored() {
        let picked = UsageWindow.tightest(
            [window(.codex, "Weekly", 99, stale: true), window(.claude, "Session", 20)],
            preferring: .codex)
        XCTAssertEqual(picked?.source, .claude)
    }

    func testTiePrefersCurrentProvider() {
        let windows = [window(.claude, "Weekly", 50), window(.codex, "Weekly", 50)]
        XCTAssertEqual(UsageWindow.tightest(windows, preferring: .codex)?.source, .codex)
        XCTAssertEqual(UsageWindow.tightest(windows, preferring: .claude)?.source, .claude)
    }

    func testNoWindowsOrOnlyStaleGivesNil() {
        XCTAssertNil(UsageWindow.tightest([], preferring: .claude))
        XCTAssertNil(UsageWindow.tightest([window(.antigravity, "Weekly", 80, stale: true)], preferring: .claude))
    }

    func testTooltipNamesWindowPercentAndAbsolutePlusRelativeReset() {
        let tip = window(.claude, "Weekly", 95).tooltip()
        XCTAssertTrue(tip.hasPrefix("Claude weekly · 95% · resets "), tip)
        XCTAssertTrue(tip.contains(" · in "), tip)
    }
}
