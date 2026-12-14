import XCTest
@testable import notchi

final class PanelSettingsViewTests: XCTestCase {
    func testUsageBadgeShowsConnectedWhenClaudeUsageIsConnected() {
        XCTAssertEqual(PanelUsageBadgeState.resolve(isUsageEnabled: true, isClaudeUsageConnected: true), .connected)
    }

    func testUsageBadgeShowsSetUpWhenQuotaIsOff() {
        XCTAssertEqual(PanelUsageBadgeState.resolve(isUsageEnabled: false, isClaudeUsageConnected: false), .setup)
    }

    func testUsageBadgeShowsNotConnectedWhenQuotaIsOnButSignedOut() {
        XCTAssertEqual(PanelUsageBadgeState.resolve(isUsageEnabled: true, isClaudeUsageConnected: false), .notConnected)
    }
}
