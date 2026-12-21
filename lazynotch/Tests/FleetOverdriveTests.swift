import XCTest
@testable import lazynotch

final class FleetOverdriveTests: XCTestCase {
    // MARK: Diff peek

    func testDiffPeekDropsSharedContextAndKeepsTheChange() {
        let lines = DiffPeek.lines(old: "a\nb\nold\nc", new: "a\nb\nnew\nc")
        XCTAssertEqual(lines, [.init(kind: .removed, text: "old"), .init(kind: .added, text: "new")])
    }

    func testDiffPeekSplitsTheSixLineBudget() {
        let old = (1...10).map { "old \($0)" }.joined(separator: "\n")
        let new = (1...10).map { "new \($0)" }.joined(separator: "\n")
        let lines = DiffPeek.lines(old: old, new: new) ?? []
        XCTAssertEqual(lines.count, 6)
        XCTAssertEqual(lines.filter { $0.kind == .removed }.count, 3)
        XCTAssertEqual(lines.first?.text, "old 1")
        XCTAssertEqual(lines.last?.text, "new 3")
    }

    func testDiffPeekGivesUnusedBudgetToTheOtherSide() {
        let new = (1...8).map { "line \($0)" }.joined(separator: "\n")
        let lines = DiffPeek.lines(old: "x", new: new) ?? []
        XCTAssertEqual(lines.map(\.kind), [.removed] + Array(repeating: .added, count: 5))
    }

    func testDiffPeekReadsEditAndWriteOnly() {
        XCTAssertEqual(
            DiffPeek.lines(tool: "Write", toolInput: ["content": "hello\n"]),
            [.init(kind: .added, text: "hello")]
        )
        XCTAssertNil(DiffPeek.lines(tool: "Bash", toolInput: ["command": "ls"]))
        XCTAssertNil(DiffPeek.lines(tool: "Edit", toolInput: ["old_string": "same", "new_string": "same"]))
    }

    // MARK: Pace mark

    func testPaceMarkProjectsTheAveragePaceToReset() {
        let now = Date()
        // Half the window gone at 30% used: on pace for 60%.
        let mark = UsageMetrics.paceMark(
            percentUsed: 30, resetDate: now.addingTimeInterval(1800), length: 3600, runsOutBeforeReset: false, now: now
        )
        guard case .tick(let fraction) = mark else { return XCTFail("expected a tick, got \(String(describing: mark))") }
        XCTAssertEqual(fraction, 0.6, accuracy: 0.001)
    }

    func testPaceMarkPastTheEnd() {
        let now = Date()
        XCTAssertEqual(
            UsageMetrics.paceMark(percentUsed: 60, resetDate: now.addingTimeInterval(1800), length: 3600, runsOutBeforeReset: false, now: now),
            .pastEnd
        )
        // The recent-pace run-out the footer text reports always wins.
        XCTAssertEqual(
            UsageMetrics.paceMark(percentUsed: 10, resetDate: now.addingTimeInterval(1800), length: 3600, runsOutBeforeReset: true, now: now),
            .pastEnd
        )
    }

    func testPaceMarkWaitsForATenthOfTheWindow() {
        let now = Date()
        XCTAssertNil(UsageMetrics.paceMark(
            percentUsed: 5, resetDate: now.addingTimeInterval(3500), length: 3600, runsOutBeforeReset: false, now: now
        ))
        XCTAssertNil(UsageMetrics.paceMark(
            percentUsed: 5, resetDate: now.addingTimeInterval(1800), length: nil, runsOutBeforeReset: false, now: now
        ))
    }

    @MainActor
    func testFooterPeriodLengthsMatchTheUsagePage() {
        XCTAssertEqual(MainUsageBarPeriod.session.length(for: .claude), UsageMetrics.sessionLength)
        XCTAssertEqual(MainUsageBarPeriod.session.length(for: .devin), UsageMetrics.dayLength)
        XCTAssertEqual(MainUsageBarPeriod.weekly.length(for: .codex), UsageMetrics.weekLength)
    }

    // MARK: Plan segments

    @MainActor
    func testPlanSegmentsKeepTheCapsuleLength() throws {
        let width = try XCTUnwrap(PlanSegments.width(steps: 4, total: 38))
        XCTAssertEqual(width * 4 + PlanSegments.gap * 3, 38, accuracy: 0.001)
    }

    @MainActor
    func testPlanSegmentsFallBackWhenStepsWouldBeTooThin() {
        XCTAssertNil(PlanSegments.width(steps: 4, total: 8))
        XCTAssertNil(PlanSegments.width(steps: 1, total: 38))
        XCTAssertNotNil(PlanSegments.width(steps: 3, total: 8))
    }

    // MARK: Hold to allow

    @MainActor
    func testOnlyDangerAllowOptionsNeedADeliberateAct() {
        XCTAssertTrue(QuestionPromptView.needsDeliberateAllow(decision: .allowOnce, risk: .danger))
        XCTAssertTrue(QuestionPromptView.needsDeliberateAllow(decision: .allowAndRemember, risk: .danger))
        XCTAssertFalse(QuestionPromptView.needsDeliberateAllow(decision: .deny, risk: .danger))
        XCTAssertFalse(QuestionPromptView.needsDeliberateAllow(decision: .allowOnce, risk: .review))
        XCTAssertFalse(QuestionPromptView.needsDeliberateAllow(decision: .allowOnce, risk: .safe))
        XCTAssertFalse(QuestionPromptView.needsDeliberateAllow(decision: .allowOnce, risk: nil))
    }

    @MainActor
    func testDangerHintNeverPromisesTheKeyboardShortcut() {
        for confirmsTwice in [false, true] {
            XCTAssertFalse(QuestionPromptView.allowHint(risk: .danger, confirmsTwice: confirmsTwice).contains("⌘↩"))
            XCTAssertEqual(QuestionPromptView.allowHint(risk: .safe, confirmsTwice: confirmsTwice), "⌘↩")
            XCTAssertEqual(QuestionPromptView.allowHint(risk: .review, confirmsTwice: confirmsTwice), "⌘↩")
        }
        XCTAssertNotEqual(QuestionPromptView.allowHint(risk: .danger, confirmsTwice: false), QuestionPromptView.allowHint(risk: .danger, confirmsTwice: true))
    }

    // MARK: Answer in the feed

    func testAnswerTexts() {
        XCTAssertEqual(SessionAnswer.permissionText(decision: .allow, tool: "Bash"), "You allowed Bash")
        XCTAssertEqual(SessionAnswer.permissionText(decision: .deny, tool: "Edit"), "You denied Edit")
        XCTAssertEqual(SessionAnswer.questionText(answers: ["Postgres"]), "You answered “Postgres”")
        XCTAssertEqual(SessionAnswer.questionText(answers: ["a", "b"]), "You answered 2 questions")
        XCTAssertEqual(SessionAnswer.questionText(answers: ["a", "b"], headers: ["Folder", "Date"]), "Folder: a\nDate: b")
        XCTAssertEqual(SessionAnswer.questionText(answers: ["a", "b"], headers: ["Folder", nil]), "You answered 2 questions")
    }

    @MainActor
    func testSessionKeepsTheLastFiveAnswersUntilTheNextPrompt() {
        let session = SessionData(sessionId: "answers", provider: .claude, cwd: "/tmp/answers")
        for index in 1...7 {
            session.seed { $0.recordAnswer(SessionAnswer(id: "a\(index)", timestamp: Date(), text: "You allowed Bash")) }
        }
        XCTAssertEqual(session.recentAnswers.map(\.id), ["a3", "a4", "a5", "a6", "a7"])
        session.seed { $0.clearRecentEvents() }
        XCTAssertTrue(session.recentAnswers.isEmpty)
    }
}
