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

    func testLongToolRunsFoldBetweenMessagesAndRunningCallsStay() {
        func call(_ status: ToolStatus) -> ActivityItem {
            .tool(SessionEvent(timestamp: Date(), type: "PreToolUse", tool: "Bash", status: status, toolUseId: nil, description: nil))
        }
        let message = ActivityItem.assistant(AssistantMessage(id: "m", text: "hi", timestamp: Date()))
        let running = call(.running)
        let items = [call(.success), running, call(.error), call(.success), call(.success), message, call(.success), call(.success), call(.success)]

        let folded = SessionFeedView.foldingToolRuns(items)

        guard case .earlierTools(let older) = folded.first else { return XCTFail("the long run did not fold") }
        XCTAssertEqual(older.map(\.status), [.success, .error])
        // The running call and the run's two newest stay; three calls are too few to fold.
        XCTAssertEqual(folded.dropFirst().map(\.id), [items[1], items[3], items[4], message, items[6], items[7], items[8]].map(\.id))
    }
}
