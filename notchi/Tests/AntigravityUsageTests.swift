import XCTest
@testable import notchi

final class AntigravityStatuslineTests: XCTestCase {
    private var root: URL!
    private var defaultsName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("agy-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent("home/.gemini/antigravity-cli"), withIntermediateDirectories: true)
        defaultsName = "agy-tests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: defaultsName)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: root)
        defaults.removePersistentDomain(forName: defaultsName)
    }

    private var statusline: AntigravityStatusline {
        AntigravityStatusline(
            home: root.appendingPathComponent("home"),
            supportDirectory: root.appendingPathComponent("support"),
            defaults: defaults)
    }

    private func writeSettings(_ json: String) throws {
        try Data(json.utf8).write(to: statusline.settingsURL)
    }

    private func settings() throws -> NSDictionary {
        try JSONSerialization.jsonObject(with: Data(contentsOf: statusline.settingsURL)) as! NSDictionary
    }

    private let previous: [String: Any] = [
        "type": "command", "command": "/tmp/mine.py", "enabled": true, "stack_with_default": false,
    ]

    func testInstallWithoutAPreviousStatuslineAddsOnlyThatKeyAndUninstallRemovesIt() throws {
        try writeSettings(#"{"theme":"dark"}"#)
        try statusline.install()

        let installed = try settings()
        XCTAssertEqual(installed["theme"] as? String, "dark")
        let line = installed["statusLine"] as! [String: Any]
        XCTAssertEqual(line["command"] as? String, statusline.relayCommand)
        XCTAssertEqual(line["enabled"] as? Bool, true)
        XCTAssertTrue(statusline.isInstalled)
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: statusline.relayURL.path))
        XCTAssertEqual(try Data(contentsOf: statusline.backupURL), Data(#"{"theme":"dark"}"#.utf8))
        XCTAssertFalse(FileManager.default.fileExists(atPath: statusline.previousURL.path))

        try statusline.uninstall()
        XCTAssertEqual(try settings(), ["theme": "dark"] as NSDictionary)
        XCTAssertFalse(statusline.isInstalled)
        XCTAssertFalse(FileManager.default.fileExists(atPath: statusline.relayURL.path))
    }

    func testInstallChainsToAPreviousStatuslineAndUninstallRestoresItExactly() throws {
        let data = try JSONSerialization.data(withJSONObject: ["statusLine": previous, "model": "x"])
        try data.write(to: statusline.settingsURL)

        try statusline.install()
        let line = try XCTUnwrap((try settings())["statusLine"] as? [String: Any])
        XCTAssertEqual(line["command"] as? String, statusline.relayCommand)
        XCTAssertEqual(line["enabled"] as? Bool, true)
        XCTAssertEqual(line["stack_with_default"] as? Bool, false)
        let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: statusline.previousURL)) as! NSDictionary
        XCTAssertEqual(saved, previous as NSDictionary)

        try statusline.uninstall()
        XCTAssertEqual(try settings(), ["statusLine": previous, "model": "x"] as NSDictionary)
    }

    func testReinstallKeepsTheOriginalBackupAndPreviousStatusline() throws {
        let original = try JSONSerialization.data(withJSONObject: ["statusLine": previous])
        try original.write(to: statusline.settingsURL)

        try statusline.install()
        try statusline.install()

        XCTAssertEqual(try Data(contentsOf: statusline.backupURL), original)
        let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: statusline.previousURL)) as! NSDictionary
        XCTAssertEqual(saved, previous as NSDictionary)
        try statusline.uninstall()
        XCTAssertEqual(try settings(), ["statusLine": previous] as NSDictionary)
    }

    func testInstallLeavesUnparsableSettingsUntouched() throws {
        try writeSettings("{ not json")
        XCTAssertThrowsError(try statusline.install())
        XCTAssertEqual(try Data(contentsOf: statusline.settingsURL), Data("{ not json".utf8))
        XCTAssertFalse(FileManager.default.fileExists(atPath: statusline.relayURL.path))
    }

    func testInstallIsRefusedWithoutTheAntigravityFolder() throws {
        try FileManager.default.removeItem(at: root.appendingPathComponent("home/.gemini"))
        XCTAssertFalse(statusline.isAvailable)
        XCTAssertThrowsError(try statusline.install())
    }

    // MARK: - relay script

    private func runRelay(stdin: String) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = ["-I", statusline.relayURL.path]
        let input = Pipe(), output = Pipe()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        input.fileHandleForWriting.write(Data(stdin.utf8))
        try input.fileHandleForWriting.close()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    private func payload(session: String = "s1", tokensIn: Int, tokensOut: Int) -> String {
        #"{"session_id":"\#(session)","model":{"display_name":"Gemini Test"},"context_window":{"total_input_tokens":\#(tokensIn),"total_output_tokens":\#(tokensOut)},"quota":{"gemini-5h":{"remaining_fraction":0.25,"reset_time":"2030-01-01T00:00:00Z"}}}"#
    }

    func testRelayRecordsThePayloadAndPrintsNothingWithoutAPreviousStatusline() throws {
        try statusline.install()
        let body = payload(tokensIn: 10, tokensOut: 5)
        let result = try runRelay(stdin: body)

        XCTAssertEqual(result.status, 0)
        XCTAssertEqual(result.output, "")
        XCTAssertEqual(try String(contentsOf: statusline.lastStatusURL, encoding: .utf8), body)
        let samples = AntigravitySamples.parse(try Data(contentsOf: statusline.samplesURL))
        XCTAssertEqual(samples.map(\.input), [10])
        XCTAssertEqual(samples.first?.model, "Gemini Test")
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: statusline.dataDirectory.path)
        XCTAssertEqual(Set(leftovers), ["last-status.json", "samples.jsonl"])
    }

    func testRelaySkipsASampleWhenTheTokenTotalsDidNotChange() throws {
        try statusline.install()
        _ = try runRelay(stdin: payload(tokensIn: 10, tokensOut: 5))
        _ = try runRelay(stdin: payload(tokensIn: 10, tokensOut: 5))
        _ = try runRelay(stdin: payload(tokensIn: 12, tokensOut: 5))

        XCTAssertEqual(AntigravitySamples.parse(try Data(contentsOf: statusline.samplesURL)).map(\.input), [10, 12])
    }

    func testRelayPrintsThePreviousStatuslinesOutput() throws {
        let data = try JSONSerialization.data(withJSONObject: ["statusLine": ["type": "command", "command": "tr a-z A-Z", "enabled": true]])
        try data.write(to: statusline.settingsURL)
        try statusline.install()

        let result = try runRelay(stdin: payload(tokensIn: 1, tokensOut: 1))

        XCTAssertEqual(result.status, 0)
        XCTAssertEqual(result.output, payload(tokensIn: 1, tokensOut: 1).uppercased())
    }

    func testRelaySurvivesBadJSONAndStillChains() throws {
        let data = try JSONSerialization.data(withJSONObject: ["statusLine": ["type": "command", "command": "cat", "enabled": true]])
        try data.write(to: statusline.settingsURL)
        try statusline.install()

        let result = try runRelay(stdin: "not json")

        XCTAssertEqual(result.status, 0)
        XCTAssertEqual(result.output, "not json")
        XCTAssertFalse(FileManager.default.fileExists(atPath: statusline.lastStatusURL.path))
    }
}

@MainActor
final class AntigravityUsageTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    private func time(_ iso: String) -> TimeInterval {
        ISO8601DateFormatter().date(from: iso)!.timeIntervalSince1970
    }

    private func sample(_ iso: String, session: String = "a", model: String = "G", _ input: Int, _ output: Int = 0)
        -> AntigravitySamples.Sample
    {
        .init(time: time(iso), session: session, model: model, input: input, output: output)
    }

    func testDailyDeltasAreGrowthSincePreviousSampleWithTheFirstSampleAsBaseline() {
        let buckets = AntigravitySamples.buckets(from: [
            sample("2026-03-01T10:00:00Z", 1000, 100),
            sample("2026-03-01T11:00:00Z", 1500, 160),
            sample("2026-03-01T12:00:00Z", 1500, 160),
        ], calendar: calendar)

        let totals = buckets["2026-03-01"]?["G"]
        XCTAssertEqual(totals?.input, 500)
        XCTAssertEqual(totals?.output, 60)
        XCTAssertEqual(totals?.costNanos, 0)
        XCTAssertEqual(totals?.requestCount, 1)
    }

    func testGrowthAcrossMidnightLandsOnTheLaterDay() {
        let buckets = AntigravitySamples.buckets(from: [
            sample("2026-03-01T23:50:00Z", 100),
            sample("2026-03-01T23:59:00Z", 300),
            sample("2026-03-02T00:10:00Z", 450),
        ], calendar: calendar)

        XCTAssertEqual(buckets["2026-03-01"]?["G"]?.input, 200)
        XCTAssertEqual(buckets["2026-03-02"]?["G"]?.input, 150)
    }

    func testSessionsAndModelsAreTrackedSeparately() {
        let buckets = AntigravitySamples.buckets(from: [
            sample("2026-03-01T10:00:00Z", session: "a", model: "Pro", 100),
            sample("2026-03-01T10:01:00Z", session: "b", model: "Flash", 5000),
            sample("2026-03-01T10:02:00Z", session: "a", model: "Pro", 160),
            sample("2026-03-01T10:03:00Z", session: "b", model: "Flash", 5040),
        ], calendar: calendar)

        XCTAssertEqual(buckets["2026-03-01"]?["Pro"]?.input, 60)
        XCTAssertEqual(buckets["2026-03-01"]?["Flash"]?.input, 40)
    }

    func testASessionWhoseTotalsDropIsRestartedAndCountsInFull() {
        let buckets = AntigravitySamples.buckets(from: [
            sample("2026-03-01T10:00:00Z", 1000),
            sample("2026-03-01T11:00:00Z", 2000),
            sample("2026-03-01T12:00:00Z", 30),
            sample("2026-03-01T13:00:00Z", 80),
        ], calendar: calendar)

        XCTAssertEqual(buckets["2026-03-01"]?["G"]?.input, 1000 + 30 + 50)
    }

    func testParseSkipsMalformedLines() {
        let data = Data("""
            {"t":1,"session_id":"a","model":"G","in":1,"out":2,"quota":null}
            garbage
            {"t":2,"session_id":"a","in":3,"out":4}

            """.utf8)
        XCTAssertEqual(AntigravitySamples.parse(data).map(\.input), [1, 3])
    }

    func testQuotaUsedPercentIsOneMinusRemainingFractionSoonestResetFirst() throws {
        let payload = Data(#"""
            {"plan_tier":"Google AI Pro · Trial","quota":{
              "gemini-weekly":{"remaining_fraction":0.08,"reset_time":"2030-01-08T00:00:00Z","reset_in_seconds":99},
              "gemini-5h":{"remaining_fraction":0.23,"reset_time":"2030-01-01T05:00:00Z","reset_in_seconds":5}}}
            """#.utf8)

        let status = try XCTUnwrap(AntigravityStatus(payload: payload))

        XCTAssertEqual(status.planTier, "Google AI Pro · Trial")
        XCTAssertEqual(status.quotas.map(\.name), ["gemini-5h", "gemini-weekly"])
        XCTAssertEqual(status.quotas.map(\.period.usagePercentage), [77, 92])
        XCTAssertEqual(status.quotas[0].period.resetsAt, "2030-01-01T05:00:00Z")
        XCTAssertEqual(status.quotas[1].title, String(localized: "Weekly"))
    }

    func testStatusRejectsAPayloadThatIsNotAnObject() {
        XCTAssertNil(AntigravityStatus(payload: Data("[1]".utf8)))
    }

    func testAntigravityStatsChartAndTooltipNeverShowADollarAmount() {
        let buckets = AntigravitySamples.buckets(from: [
            sample("2026-03-01T10:00:00Z", 0),
            sample("2026-03-01T11:00:00Z", 2_000_000, 300_000),
            sample("2026-03-02T10:00:00Z", 2_500_000, 400_000),
        ], calendar: calendar)
        let now = time("2026-03-02T12:00:00Z")
        let ranges: [CostRange] = [.last7, .last30, .month(offset: 0), .allTime]

        for range in ranges {
            let report = DailyCostReport.make(
                provider: .antigravity, buckets: buckets, range: range, now: Date(timeIntervalSince1970: now), calendar: calendar)
            XCTAssertGreaterThan(report.windowTokens, 0)
            for selected in [nil, report.entries.last(where: { $0.totalTokens > 0 })] {
                let items = CostDashboardView.statItems(
                    report, selected: selected, range: range, now: Date(timeIntervalSince1970: now), calendar: calendar)
                for item in items {
                    XCTAssertFalse((item.title + item.value + (item.subtitle ?? "")).contains("$"), "\(range)")
                }
            }
            for segment in report.entries.flatMap(\.segments) {
                XCTAssertFalse(CostDashboardView.segmentDetail(segment, provider: .antigravity).contains("$"))
                XCTAssertGreaterThan(report.chartValue(segment), 0)
            }
            XCTAssertFalse(UsageDetailView.breakdownDetail(report).contains("$"))
        }
    }

    func testStoreBuildsTokenHistoryFromTheRelaysSamples() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("agy-store-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let statusline = AntigravityStatusline(
            home: root.appendingPathComponent("home"), supportDirectory: root.appendingPathComponent("support"),
            defaults: UserDefaults(suiteName: "agy-store-\(UUID().uuidString)")!)
        try FileManager.default.createDirectory(at: statusline.dataDirectory, withIntermediateDirectories: true)
        let lines = [
            #"{"t":\#(Int(time("2026-03-01T10:00:00Z"))),"session_id":"a","model":"G","in":10,"out":0,"quota":null}"#,
            #"{"t":\#(Int(time("2026-03-01T11:00:00Z"))),"session_id":"a","model":"G","in":110,"out":20,"quota":null}"#,
        ]
        try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: statusline.samplesURL)

        let store = AntigravityUsageStore(statusline: statusline, calendar: calendar, ledgerURL: nil)
        await store.costStore.refresh()

        let total = store.costStore.buckets["2026-03-01"]?["G"]
        XCTAssertEqual(total?.totalTokens, 120)
        let isShown = store.isShown
        XCTAssertTrue(isShown)
    }
}
