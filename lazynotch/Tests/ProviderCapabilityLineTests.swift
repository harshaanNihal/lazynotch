import XCTest
@testable import lazynotch

final class ProviderCapabilityLineTests: XCTestCase {
    func testEachProviderShowsItsHonestCapabilityLine() {
        let table: [(AgentProvider, String)] = [
            (.claude, "Approve and answer here"),
            (.codex, "Activity and some waits. Answer in Codex"),
            (.devin, "Activity only. Waits are not seen"),
            (.cursor, "Activity only. Waits are not seen"),
            (.antigravity, "Usage only"),
        ]
        for (provider, expected) in table {
            XCTAssertEqual(provider.capabilities.capabilityLine, expected, "\(provider)")
        }
    }
}
