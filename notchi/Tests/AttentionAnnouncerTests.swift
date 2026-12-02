import XCTest
@testable import notchi

final class AttentionAnnouncerTests: XCTestCase {
    func testAnnouncementsRateLimitPerSessionToTenSeconds() {
        let key = ProviderSessionKey(provider: .claude, rawSessionId: "s1")
        let base = Date(timeIntervalSince1970: 1_000)

        let events = [
            AttentionEvent(sessionKey: key, agentTitle: "repo-a", toolSummary: "Bash", timestamp: base),
            AttentionEvent(sessionKey: key, agentTitle: "repo-a", toolSummary: "Edit", timestamp: base.addingTimeInterval(5)),
            AttentionEvent(sessionKey: key, agentTitle: "repo-a", toolSummary: "Write", timestamp: base.addingTimeInterval(11)),
        ]

        let result = AttentionAnnouncer.announcements(events: events)
        XCTAssertEqual(result, [
            "repo-a needs approval: Bash",
            "repo-a needs approval: Write",
        ])
    }

    func testAnnouncementsGroupThreeOrMoreSessionsWithinTwoSeconds() {
        let base = Date(timeIntervalSince1970: 2_000)
        let events = [
            AttentionEvent(
                sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "s1"),
                agentTitle: "repo-a",
                toolSummary: "Bash",
                timestamp: base
            ),
            AttentionEvent(
                sessionKey: ProviderSessionKey(provider: .codex, rawSessionId: "s2"),
                agentTitle: "repo-b",
                toolSummary: "Edit",
                timestamp: base.addingTimeInterval(0.8)
            ),
            AttentionEvent(
                sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "s3"),
                agentTitle: "repo-c",
                toolSummary: "Write",
                timestamp: base.addingTimeInterval(1.9)
            ),
        ]

        let result = AttentionAnnouncer.announcements(events: events)
        XCTAssertEqual(result, ["3 agents need you"])
    }

    func testAnnouncementsDoNotGroupTwoSessionsWithinTwoSeconds() {
        let base = Date(timeIntervalSince1970: 3_000)
        let events = [
            AttentionEvent(
                sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "s1"),
                agentTitle: "repo-a",
                toolSummary: "Bash",
                timestamp: base
            ),
            AttentionEvent(
                sessionKey: ProviderSessionKey(provider: .codex, rawSessionId: "s2"),
                agentTitle: "repo-b",
                toolSummary: nil,
                timestamp: base.addingTimeInterval(1.0)
            ),
        ]

        let result = AttentionAnnouncer.announcements(events: events)
        XCTAssertEqual(result, [
            "repo-a needs approval: Bash",
            "repo-b needs approval",
        ])
    }

    func testShouldNotifyWaitingSkipsSessionsAlreadyWaiting() {
        XCTAssertFalse(AttentionAnnouncer.shouldNotifyWaiting(wasWaiting: true, nowWaiting: true))
        XCTAssertFalse(AttentionAnnouncer.shouldNotifyWaiting(wasWaiting: true, nowWaiting: false))
        XCTAssertFalse(AttentionAnnouncer.shouldNotifyWaiting(wasWaiting: false, nowWaiting: false))
        XCTAssertTrue(AttentionAnnouncer.shouldNotifyWaiting(wasWaiting: false, nowWaiting: true))
    }
}
