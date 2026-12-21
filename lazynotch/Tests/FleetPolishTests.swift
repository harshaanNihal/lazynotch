import XCTest
@testable import lazynotch

@MainActor
final class FleetPolishTests: XCTestCase {
    func testStripCaptionSwitchesToHoursAndDays() {
        XCTAssertEqual(FlockStrip.sessionCaption(mood: .working, minutes: 780), "\(PetMood.working.label) · 13h")
        XCTAssertEqual(FlockStrip.sessionCaption(mood: .working, minutes: 3000), "\(PetMood.working.label) · 2d")
        XCTAssertEqual(FlockStrip.sessionCaption(mood: .needsYou, minutes: 90, narrow: true), "2h")
    }

    func testSharedFlockTitlesAreNumberedAcrossHookedAndHookless() {
        let members = [
            FlockMember(id: "a", title: "lazynotch", mood: .idle, startedAt: nil),
            FlockMember(id: "b", title: "lazynotch", mood: .idle, startedAt: nil),
            FlockMember(id: "c", title: "db-tools", mood: .idle, startedAt: nil),
        ]
        XCTAssertEqual(FlockRoster.numberingSharedTitles(members).map(\.title), ["lazynotch #1", "lazynotch #2", "db-tools"])
    }

    func testActivityPreviewNamesLastToolAndEllipsisCutsProse() {
        let session = SessionData(sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "preview"), cwd: "/tmp/x")
        session.seed { $0.recordAssistantMessages([AssistantMessage(id: "1", text: String(repeating: "a", count: 60), timestamp: Date())], now: Date()) }
        XCTAssertEqual(session.activityPreview, String(repeating: "a", count: 50) + "…")
        XCTAssertTrue(session.activityPreviewIsProse)
    }
}
