import XCTest
@testable import notchi

/// Capture mode must show neutral sample data only. Every test passes the mode in, never reading the real environment.
final class CaptureDataTests: XCTestCase {
    func testListeningPortsCaptureModeReturnsSampleWithoutScanning() {
        XCTAssertEqual(ListeningPorts.scan(captureMode: true), ListeningPorts.captureSample)
        XCTAssertEqual(ListeningPorts.captureSample.map(\.port), [3000, 5173, 8080])
    }

    func testScreensStartInCaptureModeEvenWithItsSwitchOff() {
        XCTAssertTrue(SectionServices.startsClips(switchOn: false, captureMode: true))
        XCTAssertFalse(SectionServices.startsClips(switchOn: false, captureMode: false))
        XCTAssertTrue(SectionServices.startsClips(switchOn: true, captureMode: false))
    }

    func testCaptureModeIgnoresRealFocusAndLiveEarsUnlessAskedFor() {
        let real = AttentionContext(focusHoldsFinishes: true, liveEars: true)
        XCTAssertEqual(CaptureMode.neutral(real, captureMode: false, environment: [:]).focusHoldsFinishes, true)
        let off = CaptureMode.neutral(real, captureMode: true, environment: [:])
        XCTAssertFalse(off.focusHoldsFinishes)
        XCTAssertFalse(off.liveEars)
        let on = CaptureMode.neutral(AttentionContext(), captureMode: true, environment: ["NOTCHDECK_FOCUS": "1", "NOTCHDECK_LIVE_EARS": "1"])
        XCTAssertTrue(on.focusHoldsFinishes)
        XCTAssertTrue(on.liveEars)
    }

    // MARK: Usage

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }
    private let now = Date(timeIntervalSince1970: 1_797_250_000)

    func testSampleLimitsLeaveBothProvidersWithData() {
        let claude = ClaudeUsageService()
        let codex = CodexUsageService()
        XCTAssertFalse(claude.hasUsageData)
        claude.applyCaptureSample()
        codex.applyCaptureSample()
        XCTAssertTrue(claude.hasUsageData)
        XCTAssertTrue(codex.hasUsageData)
        XCTAssertEqual(claude.currentUsage?.usagePercentage, 38)
        XCTAssertNotNil(claude.currentWeeklyUsage?.resetDate)
    }

    func testSampleCostHistoryCoversTheWindowAndSkipsEmptyProviders() {
        let claude = CaptureUsageSample.buckets(provider: .claude, now: now, calendar: utc)
        XCTAssertEqual(claude.count, CaptureUsageSample.days)
        XCTAssertGreaterThan(claude.values.flatMap(\.values).reduce(0) { $0 + $1.costNanos }, 0)
        XCTAssertEqual(claude, CaptureUsageSample.buckets(provider: .claude, now: now, calendar: utc))
        XCTAssertFalse(CaptureUsageSample.buckets(provider: .codex, now: now, calendar: utc).isEmpty)
        XCTAssertTrue(CaptureUsageSample.buckets(provider: .devin, now: now, calendar: utc).isEmpty)
    }

    func testSampleAgentHoursFillAWeekOfGrid() {
        let report = CaptureUsageSample.agentHours(now: now, calendar: utc)
        XCTAssertEqual(report.dayCount, AgentHoursReport.maxDays)
        XCTAssertFalse(report.isEmpty)
        XCTAssertNotNil(report.peak)
    }

    func testClaudeTabOverrideStaysOnClaudeOnceItHasData() {
        // Without sample data Claude fell back to Codex, which is why NOTCHDECK_USAGE_TAB=claude landed there.
        XCTAssertEqual(UsageDetailView.resolvedProvider(selected: .claude, claudeHasData: false, codexHasData: true), .codex)
        XCTAssertEqual(UsageDetailView.resolvedProvider(selected: .claude, claudeHasData: true, codexHasData: true), .claude)
    }
}
