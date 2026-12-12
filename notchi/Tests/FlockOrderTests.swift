import XCTest
@testable import notchi

final class FlockOrderTests: XCTestCase {
    private func member(_ id: String, mood: PetMood) -> FlockMember {
        FlockMember(id: id, title: id, mood: mood, startedAt: nil)
    }

    func testNeedsYouMovesFirstWhileRestStayStable() {
        let input = [
            member("s1-working", mood: .working),
            member("s2-idle", mood: .idle),
            member("herdr-needs", mood: .needsYou),
            member("s3-asleep", mood: .asleep),
            member("proc-needs", mood: .needsYou),
            member("s4-working", mood: .working),
        ]

        let result = ExpandedPanelView.ordered(input)

        XCTAssertEqual(
            result.map(\.id),
            ["herdr-needs", "proc-needs", "s1-working", "s2-idle", "s3-asleep", "s4-working"]
        )
    }

    func testEmptyInputReturnsEmpty() {
        XCTAssertTrue(ExpandedPanelView.ordered([]).isEmpty)
    }

    func testAllNeedsYouKeepsOriginalOrder() {
        let input = [
            member("first", mood: .needsYou),
            member("second", mood: .needsYou),
            member("third", mood: .needsYou),
        ]

        let result = ExpandedPanelView.ordered(input)

        XCTAssertEqual(result.map(\.id), ["first", "second", "third"])
    }

    func testSessionListPutsWaitingSessionFirstRestKeepOrder() {
        let a = SessionData(sessionId: "a", provider: .claude, cwd: "/tmp/a")
        let b = SessionData(sessionId: "b", provider: .claude, cwd: "/tmp/b")
        let c = SessionData(sessionId: "c", provider: .claude, cwd: "/tmp/c")
        c.seed { $0.updateTask(.waiting, now: Date()) }

        XCTAssertEqual(SessionStore.needsYouFirst([a, b, c]).map(\.rawSessionId), ["c", "a", "b"])
    }

    func testRememberedRuleDescriptionNamesRuleAndScope() {
        let suggestion = AnyCodable([
            "type": "addRules", "behavior": "allow", "destination": "localSettings",
            "rules": [["toolName": "Bash", "ruleContent": "npm test:*"]],
        ] as [String: Any])
        XCTAssertEqual(
            HookInteractionResponse.rememberedRuleDescription([suggestion]),
            "Allows Bash(npm test:*) in this project, for you only"
        )
    }

    func testFlockMemberIDRoundTripsEveryKind() {
        for raw in ["herdr:w1:p1", "proc:4242", "session-key"] {
            XCTAssertEqual(FlockMemberID(raw).raw, raw)
        }
        XCTAssertEqual(FlockMemberID("herdr:w1:p1"), .herdr(paneId: "w1:p1"))
        XCTAssertEqual(FlockMemberID("proc:4242"), .process(pid: 4242))
        XCTAssertEqual(FlockMemberID("proc:abc"), .session("proc:abc"))
    }
}
