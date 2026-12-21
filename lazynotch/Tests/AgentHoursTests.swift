import Foundation
import XCTest
@testable import lazynotch

final class AgentHoursTests: XCTestCase {
    private func calendar(timeZone identifier: String) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: identifier)!
        return cal
    }

    private func date(
        year: Int, month: Int, day: Int,
        hour: Int, minute: Int = 0, second: Int = 0,
        calendar: Calendar
    ) -> Date {
        calendar.date(from: DateComponents(
            year: year, month: month, day: day,
            hour: hour, minute: minute, second: second
        ))!
    }

    func testEmptyWeekProducesSevenZeroRows() {
        let cal = calendar(timeZone: "UTC")
        let now = date(year: 2026, month: 6, day: 10, hour: 15, calendar: cal)

        let report = AgentHoursReport.make(intervals: [], now: now, calendar: cal)

        XCTAssertEqual(report.dayCount, 7)
        XCTAssertEqual(report.days.count, 7)
        XCTAssertTrue(report.days.allSatisfy { $0.cells.count == 24 && $0.totalMinutes == 0 })
        XCTAssertEqual(report.totalMinutes, 0)
        XCTAssertEqual(report.maxCellMinutes, 0)
        XCTAssertNil(report.peak)
        XCTAssertNil(report.busiestDay)
        XCTAssertTrue(report.isEmpty)
    }

    func testBucketingAcrossMidnightSplitsMinutesIntoAdjacentDays() {
        let cal = calendar(timeZone: "UTC")
        let start = date(year: 2026, month: 6, day: 9, hour: 23, minute: 45, calendar: cal)
        let end = date(year: 2026, month: 6, day: 10, hour: 0, minute: 15, calendar: cal)
        let now = date(year: 2026, month: 6, day: 10, hour: 12, calendar: cal)

        let report = AgentHoursReport.make(
            intervals: [AgentActivityInterval(sessionId: "s1", provider: .claude, start: start, end: end)],
            now: now,
            calendar: cal
        )

        // Day index 5 is June 9, day index 6 is June 10.
        XCTAssertEqual(report.days[5].cells[23].minutes, 15, accuracy: 0.001)
        XCTAssertEqual(report.days[6].cells[0].minutes, 15, accuracy: 0.001)
        XCTAssertEqual(report.totalMinutes, 30, accuracy: 0.001)
        XCTAssertEqual(report.days[5].cells[23].maxAgents, 1)
        XCTAssertEqual(report.days[6].cells[0].maxAgents, 1)
    }

    func testBucketingAcrossSpringForwardDSTPreservesExactMinutes() {
        // America/New_York springs forward on 2026-03-08 at 02:00 EST -> 03:00 EDT.
        let cal = calendar(timeZone: "America/New_York")
        let start = date(year: 2026, month: 3, day: 8, hour: 1, minute: 45, calendar: cal)
        let end = start.addingTimeInterval(30 * 60) // 03:15 EDT
        let now = date(year: 2026, month: 3, day: 8, hour: 12, calendar: cal)

        let report = AgentHoursReport.make(
            intervals: [AgentActivityInterval(sessionId: "dst-spring", provider: .claude, start: start, end: end)],
            now: now,
            calendar: cal
        )

        let today = report.days[6]
        XCTAssertEqual(today.cells[1].minutes, 15, accuracy: 0.001)
        XCTAssertEqual(today.cells[2].minutes, 0, accuracy: 0.001)
        XCTAssertEqual(today.cells[3].minutes, 15, accuracy: 0.001)
        XCTAssertEqual(today.totalMinutes, 30, accuracy: 0.001)
    }

    func testBucketingAcrossFallBackDSTAccumulatesRepeatedOneAMHour() {
        // America/New_York falls back on 2026-11-01 at 02:00 EDT -> 01:00 EST.
        let cal = calendar(timeZone: "America/New_York")
        let beforeMidnight = date(year: 2026, month: 11, day: 1, hour: 0, minute: 45, calendar: cal)
        let end = beforeMidnight.addingTimeInterval(150 * 60) // 15m in 00:00, 60m + 60m in 01:00, 15m in 02:00
        let now = date(year: 2026, month: 11, day: 1, hour: 12, calendar: cal)

        let report = AgentHoursReport.make(
            intervals: [AgentActivityInterval(sessionId: "dst-fall", provider: .codex, start: beforeMidnight, end: end)],
            now: now,
            calendar: cal
        )

        let today = report.days[6]
        XCTAssertEqual(today.cells[0].minutes, 15, accuracy: 0.001)
        XCTAssertEqual(today.cells[1].minutes, 120, accuracy: 0.001)
        XCTAssertEqual(today.cells[2].minutes, 15, accuracy: 0.001)
        XCTAssertEqual(today.totalMinutes, 150, accuracy: 0.001)
        XCTAssertEqual(today.cells[1].maxAgents, 1)
    }

    func testOverlappingSessionsAcrossProvidersAddTogether() {
        let cal = calendar(timeZone: "UTC")
        let now = date(year: 2026, month: 6, day: 10, hour: 18, calendar: cal)
        let h15 = date(year: 2026, month: 6, day: 10, hour: 15, minute: 0, calendar: cal)

        let intervals = [
            AgentActivityInterval(sessionId: "c1", provider: .claude, start: h15, end: h15.addingTimeInterval(40 * 60)),
            AgentActivityInterval(sessionId: "c2", provider: .claude, start: h15.addingTimeInterval(10 * 60), end: h15.addingTimeInterval(50 * 60)),
            AgentActivityInterval(sessionId: "x1", provider: .codex, start: h15.addingTimeInterval(15 * 60), end: h15.addingTimeInterval(45 * 60)),
            AgentActivityInterval(sessionId: "a1", provider: .antigravity, start: h15.addingTimeInterval(20 * 60), end: h15.addingTimeInterval(55 * 60)),
        ]

        let report = AgentHoursReport.make(intervals: intervals, now: now, calendar: cal)
        let cell = report.days[6].cells[15]

        XCTAssertEqual(cell.minutes, 40 + 40 + 30 + 35, accuracy: 0.001)
        XCTAssertEqual(cell.maxAgents, 4)
        XCTAssertEqual(report.peak?.agents, 4)
        XCTAssertEqual(report.peak?.hour, 15)
    }

    func testSameSessionOverlappingIntervalsAreCoalescedWithoutDoubleCounting() {
        let cal = calendar(timeZone: "UTC")
        let now = date(year: 2026, month: 6, day: 10, hour: 18, calendar: cal)
        let h15 = date(year: 2026, month: 6, day: 10, hour: 15, minute: 0, calendar: cal)

        let intervals = [
            AgentActivityInterval(sessionId: "same", provider: .claude, start: h15, end: h15.addingTimeInterval(30 * 60)),
            AgentActivityInterval(sessionId: "same", provider: .claude, start: h15.addingTimeInterval(15 * 60), end: h15.addingTimeInterval(45 * 60)),
        ]

        let report = AgentHoursReport.make(intervals: intervals, now: now, calendar: cal)
        let cell = report.days[6].cells[15]

        XCTAssertEqual(cell.minutes, 45, accuracy: 0.001)
        XCTAssertEqual(cell.maxAgents, 1)
    }

    func testIntervalsFromTimestampsSplitsOnGapAndFloorsSingleTurn() {
        let cal = calendar(timeZone: "UTC")
        let t0 = date(year: 2026, month: 6, day: 10, hour: 10, minute: 0, calendar: cal)
        let timestamps = [
            t0,
            t0.addingTimeInterval(120),
            t0.addingTimeInterval(240),
            t0.addingTimeInterval(1200), // 16 min gap > 5 min
        ]

        let intervals = AgentHoursReport.intervals(
            fromTimestamps: timestamps,
            sessionId: "s",
            provider: .claude,
            maxGap: 300,
            minimumTurnDuration: 60
        )

        XCTAssertEqual(intervals.count, 2)
        XCTAssertEqual(intervals[0].start, t0)
        XCTAssertEqual(intervals[0].end, t0.addingTimeInterval(240))
        XCTAssertEqual(intervals[1].start, t0.addingTimeInterval(1200))
        XCTAssertEqual(intervals[1].end, t0.addingTimeInterval(1260))
    }

    func testScannerReadsClaudeCodexAntigravityAndNarrowsPartialWeekHonestly() throws {
        let cal = calendar(timeZone: "UTC")
        let tempRoot = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        // Only 3 days of real history (June 8, 9, 10). Nothing older exists.
        let now = date(year: 2026, month: 6, day: 10, hour: 16, calendar: cal)

        let claudeProjects = tempRoot.appendingPathComponent("claude/projects/proj")
        try FileManager.default.createDirectory(at: claudeProjects, withIntermediateDirectories: true)
        let claudeFile = claudeProjects.appendingPathComponent("sess1.jsonl")
        let claudeLines = [
            #"{"type":"user","timestamp":"2026-06-08T14:00:00.000Z","message":{"content":"hi"}}"#,
            #"{"type":"assistant","timestamp":"2026-06-08T14:30:00.000Z","message":{"id":"m1","model":"claude-sonnet-4","usage":{"input_tokens":10,"output_tokens":10}}}"#,
        ]
        // Note: 30 min gap > 5 min, so 2 runs of 1 min each; put 3 min apart so it's 30 min? Wait: add intermediate ticks 4 min apart!
        let claudeContinuousLines = (0...7).map { step -> String in
            let minute = step * 4
            let ts = String(format: "2026-06-08T14:%02d:00.000Z", minute)
            return #"{"type":"assistant","timestamp":"\#(ts)","message":{"id":"m\#(step)","model":"claude-sonnet-4","usage":{"input_tokens":10,"output_tokens":10}}}"#
        }
        _ = claudeLines
        try (claudeContinuousLines.joined(separator: "\n") + "\n").data(using: .utf8)!.write(to: claudeFile)

        let codexRoot = tempRoot.appendingPathComponent("codex/sessions")
        try FileManager.default.createDirectory(at: codexRoot, withIntermediateDirectories: true)
        let codexFile = codexRoot.appendingPathComponent("rollout.jsonl")
        let codexLines = [
            #"{"type":"event_msg","timestamp":"2026-06-10T15:00:00.000Z","payload":{"type":"token_count","info":{}}}"#,
            #"{"type":"event_msg","timestamp":"2026-06-10T15:04:00.000Z","payload":{"type":"token_count","info":{}}}"#,
        ]
        try (codexLines.joined(separator: "\n") + "\n").data(using: .utf8)!.write(to: codexFile)

        let agyURL = tempRoot.appendingPathComponent("samples.jsonl")
        let agyT = Int(date(year: 2026, month: 6, day: 10, hour: 15, minute: 2, calendar: cal).timeIntervalSince1970)
        try "{\"t\":\(agyT),\"session_id\":\"agy1\",\"model\":\"gemini\",\"in\":10,\"out\":20}\n".data(using: .utf8)!.write(to: agyURL)

        let sources = AgentHoursScanner.Sources(
            claudeProjectsRoots: [tempRoot.appendingPathComponent("claude/projects")],
            codexRoots: [codexRoot],
            devinDatabaseURL: nil,
            antigravitySamplesURL: agyURL,
            approvalLogURL: nil
        )
        let report = AgentHoursScanner.scan(sources: sources, now: now, calendar: cal)

        XCTAssertEqual(report.dayCount, 3)
        XCTAssertEqual(report.days[0].cells[14].minutes, 28, accuracy: 0.001)
        XCTAssertEqual(report.days[2].cells[15].minutes, 5, accuracy: 0.001) // 4 min Codex + 1 min Antigravity
        XCTAssertEqual(report.days[2].cells[15].maxAgents, 2)
    }

    func testAccessibilitySummaryCoversPeakBusiestDayAndTotalHours() {
        let cal = calendar(timeZone: "UTC")
        let now = date(year: 2026, month: 6, day: 10, hour: 18, calendar: cal)
        let h15 = date(year: 2026, month: 6, day: 10, hour: 15, minute: 0, calendar: cal)
        let report = AgentHoursReport.make(
            intervals: [
                AgentActivityInterval(sessionId: "a", provider: .claude, start: h15, end: h15.addingTimeInterval(60 * 60)),
                AgentActivityInterval(sessionId: "b", provider: .codex, start: h15, end: h15.addingTimeInterval(60 * 60)),
            ],
            now: now,
            calendar: cal
        )

        let summary = report.accessibilitySummary(calendar: cal, locale: Locale(identifier: "en_US"))

        XCTAssertTrue(summary.contains("last 7 days"))
        XCTAssertTrue(summary.contains("2.0"))
        XCTAssertTrue(summary.contains("15:00"))
        XCTAssertTrue(summary.contains("2 agents"))
    }

    func testIncrementalScanMatchesAFullScanAfterALogGrows() throws {
        let cal = calendar(timeZone: "UTC")
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let projects = root.appendingPathComponent("claude/projects/proj")
        try FileManager.default.createDirectory(at: projects, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let now = date(year: 2026, month: 6, day: 10, hour: 16, calendar: cal)
        let file = projects.appendingPathComponent("sess.jsonl")
        func line(_ minute: Int) -> String {
            #"{"type":"assistant","timestamp":"2026-06-10T14:\#(String(format: "%02d", minute)):00.000Z","message":{"id":"m"}}"# + "\n"
        }
        try Data((0..<4).map { line($0 * 4) }.joined().utf8).write(to: file)
        let sources = AgentHoursScanner.Sources(
            claudeProjectsRoots: [root.appendingPathComponent("claude/projects")],
            codexRoots: [], devinDatabaseURL: nil, antigravitySamplesURL: nil, approvalLogURL: nil)
        let cache = AgentHoursScanCache()

        _ = AgentHoursScanner.scan(sources: sources, now: now, calendar: cal, cache: cache)
        let unchanged = AgentHoursScanner.scan(sources: sources, now: now, calendar: cal, cache: cache)
        XCTAssertEqual(unchanged, AgentHoursScanner.scan(sources: sources, now: now, calendar: cal))

        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data((4..<8).map { line($0 * 4) }.joined().utf8))
        try handle.write(contentsOf: Data(#"{"type":"assistant","timestamp":"2026-06-10T14:3"#.utf8))
        try handle.close()

        let incremental = AgentHoursScanner.scan(sources: sources, now: now, calendar: cal, cache: cache)
        let full = AgentHoursScanner.scan(sources: sources, now: now, calendar: cal)
        XCTAssertEqual(incremental, full)
        XCTAssertEqual(incremental.totalMinutes, 28, accuracy: 0.001)
        XCTAssertEqual(cache.lastReport, incremental)
    }
}
