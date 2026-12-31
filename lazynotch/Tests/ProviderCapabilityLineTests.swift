import XCTest
@testable import lazynotch

final class ProviderCapabilityLineTests: XCTestCase {
    func testEachProviderShowsItsHonestCapabilityLine() {
        let table: [(AgentProvider, String)] = [
            (.claude, "Approve and answer here"),
            (.codex, "Activity and some waits. Answer in Codex"),
            (.devin, "Activity only. Waits are not seen"),
            (.cursor, "Activity only. Waits are not seen"),
            (.opencode, "Approve and answer here"),
            (.gemini, "Activity and waits. Answer in the terminal"),
            (.copilot, "Approve here. Questions are answered in the terminal"),
            (.antigravity, "Usage only"),
        ]
        for (provider, expected) in table {
            XCTAssertEqual(provider.capabilities.capabilityLine, expected, "\(provider)")
        }
    }
}
