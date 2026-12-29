import XCTest
@testable import lazynotch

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

        try statusline.disconnect()
        XCTAssertEqual(try settings(), ["theme": "dark"] as NSDictionary)
        XCTAssertFalse(statusline.isInstalled)
        // The relay stays, in case agy writes its command back from memory.
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: statusline.relayURL.path))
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

        try statusline.disconnect()
        XCTAssertEqual(try settings(), ["statusLine": previous, "model": "x"] as NSDictionary)
        XCTAssertTrue(FileManager.default.fileExists(atPath: statusline.previousURL.path))
    }

    func testDisconnectRestoresOnlyTheCommandAndKeepsKeysSetWhileConnected() throws {
        try JSONSerialization.data(withJSONObject: ["statusLine": previous]).write(to: statusline.settingsURL)
        try statusline.install()
        var edited = try settings() as! [String: Any]
        var line = edited["statusLine"] as! [String: Any]
        line["stack_with_default"] = true
        line["padding"] = 2
        edited["statusLine"] = line
        try JSONSerialization.data(withJSONObject: edited).write(to: statusline.settingsURL)

        try statusline.disconnect()

        let restored = try XCTUnwrap((try settings())["statusLine"] as? [String: Any])
        XCTAssertEqual(restored["command"] as? String, "/tmp/mine.py")
        XCTAssertEqual(restored["stack_with_default"] as? Bool, true)
        XCTAssertEqual(restored["padding"] as? Int, 2)
    }

    func testDisconnectLeavesAStatuslineTheUserPointedElsewhere() throws {
        try writeSettings("{}")
        try statusline.install()
        let other = #"{"statusLine":{"command":"/tmp/other.py"}}"#
        try writeSettings(other)
        try statusline.disconnect()
        XCTAssertEqual(try settings(), try JSONSerialization.jsonObject(with: Data(other.utf8)) as! NSDictionary)
    }

    func testInstallEnablesAPreviouslyDisabledStatuslineAndCreatesOwnerOnlyFolders() throws {
        let disabled = ["type": "command", "command": "/tmp/mine.py", "enabled": false] as [String: Any]
        try JSONSerialization.data(withJSONObject: ["statusLine": disabled]).write(to: statusline.settingsURL)
        try statusline.install()

        let line = try XCTUnwrap((try settings())["statusLine"] as? [String: Any])
        XCTAssertEqual(line["enabled"] as? Bool, true)
        for url in [statusline.supportDirectory, statusline.dataDirectory] {
            let mode = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? NSNumber
            XCTAssertEqual(mode?.intValue, 0o700)
        }
    }

    func testRemoveBackupDeletesTheSafetyCopy() throws {
        try writeSettings("{}")
        try statusline.install()
        XCTAssertTrue(FileManager.default.fileExists(atPath: statusline.backupURL.path))
        statusline.removeBackup()
        XCTAssertFalse(FileManager.default.fileExists(atPath: statusline.backupURL.path))
    }

    func testReinstallKeepsTheOriginalBackupAndPreviousStatusline() throws {
        let original = try JSONSerialization.data(withJSONObject: ["statusLine": previous])
        try original.write(to: statusline.settingsURL)

        try statusline.install()
        try statusline.install()

        XCTAssertEqual(try Data(contentsOf: statusline.backupURL), original)
        let saved = try JSONSerialization.jsonObject(with: Data(contentsOf: statusline.previousURL)) as! NSDictionary
        XCTAssertEqual(saved, previous as NSDictionary)
        try statusline.disconnect()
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
        // The test host's own environment can break the python3 shim on CI.
        process.environment = ["PATH": "/usr/bin:/bin", "HOME": NSHomeDirectory()]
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
        let stored = try JSONSerialization.jsonObject(with: Data(contentsOf: statusline.lastStatusURL)) as! [String: Any]
        XCTAssertEqual(Set(stored.keys), ["session_id", "model", "context_window", "quota", "plan_tier"])
        XCTAssertNotNil(AntigravityStatus(payload: try Data(contentsOf: statusline.lastStatusURL)))
        let samples = AntigravitySamples.parse(try Data(contentsOf: statusline.samplesURL))
        XCTAssertEqual(samples.map(\.input), [10])
        XCTAssertEqual(samples.first?.model, "Gemini Test")
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: statusline.dataDirectory.path)
        XCTAssertEqual(Set(leftovers), ["last-status.json", "samples.jsonl", "session-totals.json"])
    }

    func testRelayRecordsNothingForAPayloadWithoutASession() throws {
        try statusline.install()
        _ = try runRelay(stdin: payload(tokensIn: 10, tokensOut: 5))
        let before = try Data(contentsOf: statusline.lastStatusURL)

        XCTAssertEqual(try runRelay(stdin: "{}").status, 0)
        XCTAssertEqual(try runRelay(stdin: #"{"model":{"display_name":"X"}}"#).status, 0)

        XCTAssertEqual(try Data(contentsOf: statusline.lastStatusURL), before)
        XCTAssertEqual(AntigravitySamples.parse(try Data(contentsOf: statusline.samplesURL)).count, 1)
    }

    /// Before its first prompt agy sends a blank session id and zero tokens, but already the quota.
    func testRelayRecordsQuotaBeforeTheFirstPromptButNoSample() throws {
        try statusline.install()
        let fresh = #"{"session_id":"","conversation_id":"","model":{"display_name":"Gemini"},"context_window":{"total_input_tokens":0,"total_output_tokens":0},"quota":{"gemini-5h":{"remaining_fraction":1,"reset_time":"2030-01-01T00:00:00Z"}},"plan_tier":"Pro"}"#
        XCTAssertEqual(try runRelay(stdin: fresh).status, 0)

        let status = try XCTUnwrap(AntigravityStatus(payload: try Data(contentsOf: statusline.lastStatusURL)))
        XCTAssertEqual(status.quotas.map(\.name), ["gemini-5h"])
        XCTAssertEqual(status.planTier, "Pro")
        XCTAssertFalse(FileManager.default.fileExists(atPath: statusline.samplesURL.path))
    }

    func testRefreshRelayRewritesAnOutdatedScriptOnlyWhileConnected() throws {
        statusline.refreshRelayIfInstalled()
        XCTAssertFalse(FileManager.default.fileExists(atPath: statusline.relayURL.path))
        try statusline.install()
        try Data("old".utf8).write(to: statusline.relayURL)
        statusline.refreshRelayIfInstalled()
        XCTAssertEqual(try Data(contentsOf: statusline.relayURL), Data(AntigravityStatusline.relayScript.utf8))
    }

    func testRelayNeverStoresEmailCwdOrTranscriptPath() throws {
        try statusline.install()
        let body = #"{"session_id":"s1","email":"me@example.com","cwd":"/Users/me/secret","transcript_path":"/Users/me/t.jsonl","model":{"display_name":"G"},"context_window":{"total_input_tokens":1,"total_output_tokens":2}}"#
        _ = try runRelay(stdin: body)

        for url in [statusline.lastStatusURL, statusline.samplesURL] {
            let text = try String(contentsOf: url, encoding: .utf8)
            XCTAssertFalse(text.isEmpty)
            for secret in ["email", "cwd", "transcript_path", "me@example.com", "/Users/me"] {
                XCTAssertFalse(text.contains(secret), "\(url.lastPathComponent) contains \(secret)")
            }
        }
    }

    func testRelayDedupesPerSessionWhenSessionsInterleave() throws {
        try statusline.install()
        _ = try runRelay(stdin: payload(session: "a", tokensIn: 10, tokensOut: 5))
        _ = try runRelay(stdin: payload(session: "b", tokensIn: 99, tokensOut: 9))
        _ = try runRelay(stdin: payload(session: "a", tokensIn: 10, tokensOut: 5))

        let samples = AntigravitySamples.parse(try Data(contentsOf: statusline.samplesURL))
        XCTAssertEqual(samples.map(\.session), ["a", "b"])
    }

    func testRelayDoesNotChainToItselfOrWhenAlreadyRelaying() throws {
        let data = try JSONSerialization.data(withJSONObject: ["statusLine": ["type": "command", "command": "cat", "enabled": true]])
        try data.write(to: statusline.settingsURL)
        try statusline.install()
        try JSONSerialization.data(withJSONObject: ["command": statusline.relayURL.path])
            .write(to: statusline.previousURL)

        let result = try runRelay(stdin: payload(tokensIn: 1, tokensOut: 1))
        XCTAssertEqual(result.status, 0)
        XCTAssertEqual(result.output, "")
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

    /// The usage page's timer stops when that page closes; the closed-notch ring still needs the CLI's later readings.
    @MainActor
    func testAStartedStoreFollowsTheCLIWithTheUsagePageClosed() async throws {
        try statusline.install()
        func report(remaining: Double) throws {
            let json = #"{"quota":{"gemini-5h":{"remaining_fraction":\#(remaining),"reset_time":"2030-01-01T00:00:00Z"}}}"#
            try Data(json.utf8).write(to: statusline.lastStatusURL)
        }
        try report(remaining: 0.75)
        let store = AntigravityUsageStore(statusline: statusline, ledgerURL: nil, ringInterval: 0.05)
        store.start()
        defer { store.stop() }
        store.startPolling()
        store.stopPolling()
        XCTAssertEqual(store.windows.map(\.percentage), [25])

        try report(remaining: 0.25)
        for _ in 0..<100 where store.windows.map(\.percentage) != [75] { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(store.windows.map(\.percentage), [75])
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
        // An API-price estimate (Pro tier: $1.25/M in, $10/M out) so the All chart can show Antigravity.
        XCTAssertEqual(totals?.costNanos, 1_225_000)
        XCTAssertEqual(totals?.requestCount, 1)
    }

    func testFlashModelsUseTheFlashPriceTier() {
        XCTAssertEqual(AntigravitySamples.apiEquivalentNanos(model: "Gemini 3 Flash", input: 1_000_000, output: 1_000_000),
                       2_800_000_000)
        XCTAssertEqual(AntigravitySamples.apiEquivalentNanos(model: "Gemini 3 Pro", input: 1_000_000, output: 0),
                       1_250_000_000)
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

    func testASessionWhoseTotalsDropStartsANewBaselineAndCountsNothingForThatSample() {
        let buckets = AntigravitySamples.buckets(from: [
            sample("2026-03-01T10:00:00Z", 1000),
            sample("2026-03-01T11:00:00Z", 2000),
            sample("2026-03-01T12:00:00Z", 30),
            sample("2026-03-01T13:00:00Z", 80),
        ], calendar: calendar)

        XCTAssertEqual(buckets["2026-03-01"]?["G"]?.input, 1000 + 50)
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
                    // Values are tokens; a dollar figure only ever appears as the labelled API-price estimate.
                    XCTAssertFalse((item.title + item.value).contains("$"), "\(range)")
                    if let subtitle = item.subtitle, subtitle.contains("$") {
                        XCTAssertTrue(subtitle.hasPrefix("≈ ") && subtitle.hasSuffix("at API prices"), subtitle)
                    }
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

    // MARK: - critique fixes

    func testBackgroundRunsAreCountedFromTheTranscriptsAndNoChatTwice() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("agy-chats-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let statusline = AntigravityStatusline(home: root, supportDirectory: root.appendingPathComponent("support"), defaults: UserDefaults(suiteName: "agy-chats-tests")!)
        let logs = statusline.configDirectory.appendingPathComponent("brain/chat-a/.system_generated/logs")
        try FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: statusline.settingsURL)
        try statusline.install()
        let transcript = logs.appendingPathComponent("transcript.jsonl")
        let first = #"{"source":"USER","content":"private words","created_at":"2026-12-28T10:00:00Z"}"# + "\n"
            + #"{"source":"MODEL","content":"private reply","created_at":"2026-12-28T10:00:05Z","model":"gemini-4-hydrogen-tiered-high","input_tokens":1000000,"cache_read_tokens":2000000,"output_tokens":100000}"# + "\n"
        try Data(first.utf8).write(to: transcript)
        // The relay saw chat-a too, and a chat-b whose transcript is gone.
        try FileManager.default.createDirectory(at: statusline.dataDirectory, withIntermediateDirectories: true)
        let day = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-28T10:00:00Z")).timeIntervalSince1970
        let samples = ["chat-a", "chat-b"].flatMap { chat in [0, 7].map { #"{"t":\#(day + Double($0)),"session_id":"\#(chat)","model":"Gemini 4 Hydrogen (High)","in":\#($0 * 10),"out":\#($0)}"# } }
        try Data(samples.joined(separator: "\n").utf8).write(to: statusline.samplesURL)

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let store = AntigravityUsageStore(statusline: statusline, calendar: calendar, ledgerURL: nil)
        await store.costStore.refresh()
        let total = try XCTUnwrap(store.costStore.buckets["2026-12-28"]?["Gemini 4 Hydrogen (High)"])
        XCTAssertEqual([total.input, total.cacheRead, total.output], [1_000_070, 2_000_000, 100_007])
        XCTAssertEqual(total.costUSD, 1.25 + 0.25 + 1.0, accuracy: 0.001)

        // A reply added later is picked up; a line still being written is not.
        try Data((first + #"{"created_at":"2026-12-28T11:00:00Z","model":"gemini-4-hydrogen-high","input_tokens":5,"output_tokens":5}"# + "\n" + #"{"created_at":"2026-12-28T11:00"#).utf8).write(to: transcript)
        await store.costStore.refresh()
        XCTAssertEqual(store.costStore.buckets["2026-12-28"]?["Gemini 4 Hydrogen (High)"]?.input, 1_000_075)
    }

    func testTranscriptModelIdsReadLikeTheStatuslines() {
        XCTAssertEqual(AntigravityTranscripts.name("gemini-4-hydrogen-high"), "Gemini 4 Hydrogen (High)")
        XCTAssertEqual(AntigravityTranscripts.name("gemini-4-hydrogen-tiered-high"), "Gemini 4 Hydrogen (High)")
        XCTAssertEqual(AntigravityTranscripts.name("gemini-3.5-flash-lite"), "Gemini 3.5 Flash Lite")
    }

    func testAllTabBreakdownShowsTheEstimateSoRowsAddUpToTheTotal() {
        let buckets: DayModelBuckets = ["2026-03-01": ["Gemini": ModelTokenTotals(
            input: 1_000_000, costNanos: 1_250_000_000, requestCount: 1, pricedCount: 1)]]
        let report = DailyCostReport.make(
            provider: .antigravity, buckets: buckets, range: .last30,
            now: Date(timeIntervalSince1970: time("2026-03-02T12:00:00Z")), calendar: calendar)
        XCTAssertFalse(UsageDetailView.breakdownDetail(report).contains("$"))
        XCTAssertTrue(UsageDetailView.breakdownDetail(report, showsEstimate: true).hasPrefix("≈ $1.25"))
    }

    func testCaptionSaysSinceWhenTokensWereCounted() {
        XCTAssertNil(UsageDetailView.antigravityCaption(planTier: nil, firstDayKey: nil, calendar: calendar))
        XCTAssertEqual(UsageDetailView.antigravityCaption(planTier: "Pro", firstDayKey: nil, calendar: calendar), "Pro")
        let caption = UsageDetailView.antigravityCaption(planTier: "Pro", firstDayKey: "2026-03-04", calendar: calendar)
        XCTAssertTrue(caption?.hasPrefix("Pro · ") == true, caption ?? "nil")
        XCTAssertTrue(caption?.contains("4") == true, caption ?? "nil")
    }

    func testModelNameDropsTheEffortLevel() {
        XCTAssertEqual(CostStatFormatter.modelName("Gemini 4 Hydrogen (High)"), "Gemini 4 Hydrogen")
    }

    func testLongGptNamesKeepTheirPrefixWhereThereIsRoom() {
        XCTAssertEqual(CostStatFormatter.modelName("gpt-6.1-sol"), "6.1-sol")
        XCTAssertEqual(CostStatFormatter.modelName("gpt-6.1-sol", compact: false), "GPT-6.1-sol")
    }

    func testTheFiveHourWindowIsCalledASessionLikeClaudes() {
        let status = AntigravityStatus(payload: Data(#"{"quota":{"gemini-5h":{"remaining_fraction":0.5},"gemini-weekly":{"remaining_fraction":0.5}}}"#.utf8))
        XCTAssertEqual(Set(status?.quotas.map(\.title) ?? []), ["Session", "Weekly"])
    }
}
