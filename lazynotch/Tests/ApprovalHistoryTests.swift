import XCTest
@testable import lazynotch

final class ApprovalHistoryTests: XCTestCase {
    private let rule = "Bash(npm test:*)"
    private let cwd = "/tmp/project"

    private func record(
        _ decision: ApprovalDecision = .allow,
        by: ApprovalActor = .user,
        risk: PermissionRisk = .review,
        rule: String? = "Bash(npm test:*)",
        destination: String? = "localSettings",
        cwd: String = "/tmp/project",
        seconds: TimeInterval = 0
    ) -> ApprovalRecord {
        ApprovalRecord(
            time: Date(timeIntervalSince1970: 1_700_000_000 + seconds),
            provider: .claude, sessionId: "s", cwd: cwd, tool: "Bash",
            risk: risk, decision: decision, by: by, summary: "Bash: npm test",
            rule: rule, ruleDestination: destination
        )
    }

    private func standing(_ records: [ApprovalRecord], rule: String? = nil) -> Int? {
        ApprovalHistory(records: records).standing(rule: rule ?? self.rule, cwd: cwd)
    }

    func testThreeAllowsQualifyTwoDoNot() {
        XCTAssertNil(standing([record(), record()]))
        XCTAssertEqual(standing([record(), record(), record()]), 3)
    }

    func testOneDenyDisqualifies() {
        XCTAssertNil(standing([record(), record(), record(), record(.deny)]))
    }

    func testDangerRecordDisqualifies() {
        XCTAssertNil(standing([record(), record(), record(), record(risk: .danger)]))
    }

    func testAlreadyRememberedDisqualifies() {
        XCTAssertNil(standing([record(), record(), record(), record(.allowRemember)]))
    }

    func testScopedPerFolder() {
        let records = [record(), record(), record(), record(cwd: "/tmp/other")]
        XCTAssertEqual(standing(records), 3)
        XCTAssertNil(ApprovalHistory(records: records).standing(rule: rule, cwd: "/tmp/other"))
    }

    func testOnlyLocalSettingsRulesCount() {
        XCTAssertNil(standing([record(destination: "userSettings"), record(destination: "userSettings"), record(destination: "userSettings")]))
        XCTAssertNil(standing([record(destination: nil), record(destination: nil), record(destination: nil)]))
    }

    func testRecordsWithoutRuleAreIgnored() {
        XCTAssertNil(standing([record(rule: nil), record(rule: nil), record(rule: nil)]))
    }

    func testApproveAllIsNotCounted() {
        XCTAssertNil(standing([record(by: .approveAll), record(by: .approveAll), record(by: .approveAll)]))
        XCTAssertEqual(standing([record(by: .approveAll), record(), record(), record()]), 3)
    }

    func testDangerousRuleTextIsDisqualified() {
        func three(_ rule: String) -> Int? { standing([record(rule: rule), record(rule: rule), record(rule: rule)], rule: rule) }
        XCTAssertNil(three("Bash(git push:*)"))
        XCTAssertNil(three("Bash(rm -rf node_modules)"))
        XCTAssertNil(three("Bash"))
        XCTAssertEqual(three("Bash(npm test:*)"), 3)
        XCTAssertEqual(three("WebFetch(domain:example.com)"), 3)
        XCTAssertNil(three("Bash(npm test:*), Bash(git push:*)"))
        XCTAssertEqual(three("Bash(npm test:*), Bash(npm run lint:*)"), 3)
    }

    func testFrequentIsSortedAndLimited() {
        var records = (0..<5).map { record(rule: "Bash(swift build:*)", seconds: Double($0)) }
        records += (0..<3).map { record(rule: "Bash(npm test:*)", seconds: Double($0)) }
        records += (0..<2).map { record(rule: "Bash(ls:*)", seconds: Double($0)) }
        let frequent = ApprovalHistory(records: records).frequent(limit: 5)
        XCTAssertEqual(frequent.map(\.rule), ["Bash(swift build:*)", "Bash(npm test:*)"])
        XCTAssertEqual(frequent.map(\.allows), [5, 3])
        XCTAssertEqual(ApprovalHistory(records: records).frequent(limit: 1).count, 1)
    }
}
