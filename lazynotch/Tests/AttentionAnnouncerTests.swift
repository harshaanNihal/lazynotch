import XCTest
@testable import lazynotch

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

    func testAFreshWaitIsAnnouncedEvenInsideTheCooldownButRepeatsAreNot() {
        let key = ProviderSessionKey(provider: .claude, rawSessionId: "s1")
        let base = Date(timeIntervalSince1970: 3_000)
        var lastAnnounced: [ProviderSessionKey: Date] = [:]

        let first = AttentionEvent(sessionKey: key, agentTitle: "repo-a", toolSummary: "Bash", timestamp: base, isNewWait: true)
        let again = AttentionEvent(sessionKey: key, agentTitle: "repo-a", toolSummary: "Edit", timestamp: base.addingTimeInterval(4), isNewWait: true)
        let reminder = AttentionEvent(sessionKey: key, agentTitle: "repo-a", toolSummary: "Edit", timestamp: base.addingTimeInterval(6))

        XCTAssertEqual(AttentionAnnouncer.announcements(events: [first], lastAnnouncedAt: &lastAnnounced).count, 1)
        XCTAssertEqual(AttentionAnnouncer.announcements(events: [again], lastAnnouncedAt: &lastAnnounced), ["repo-a needs approval: Edit"])
        XCTAssertTrue(AttentionAnnouncer.announcements(events: [reminder], lastAnnouncedAt: &lastAnnounced).isEmpty)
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
}
