import XCTest
@testable import lazynotch

@MainActor
final class SettingsOverdriveTests: XCTestCase {
    // MARK: G4-S-1 First light

    func testSetupTestNeverRunsTheCodexScript() {
        XCTAssertNil(SetupHookTest.provider(toTest: [.codex]))
        XCTAssertNil(SetupHookTest.provider(toTest: [.codex, .opencode]))
        XCTAssertEqual(SetupHookTest.provider(toTest: [.codex, .devin]), .devin)
        XCTAssertEqual(SetupHookTest.provider(toTest: [.claude, .codex]), .claude)
        XCTAssertNil(SetupHookTest.scriptURL(for: .codex))
        XCTAssertEqual(SetupHookTest.scriptURL(for: .claude), HookInstaller.sharedHookScriptURL())
    }

    func testSetupTestPayloadIsAnInertSessionStart() throws {
        let id = SetupHookTest.sessionIdPrefix + "abc"
        let data = SetupHookTest.payload(sessionId: id, cwd: "/tmp", provider: .claude)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: String])
        XCTAssertEqual(object["hook_event_name"], "SessionStart")
        XCTAssertEqual(object["session_id"], id)
        XCTAssertEqual(object["cwd"], "/tmp")
        // Both adapters must accept it, or the event never reaches the app.
        XCTAssertEqual(NormalizedAgentEvent.claudeEvent(named: "SessionStart"), .sessionStarted)
        XCTAssertEqual(NormalizedAgentEvent.devinEvent(named: "SessionStart"), .sessionStarted)
        XCTAssertTrue(SetupHookTest.isTestSession(id))
        XCTAssertFalse(SetupHookTest.isTestSession("real-session"))
    }

    func testSetupTestFailureNamesTheProvider() {
        XCTAssertTrue(SetupHookTest.message(for: .noEvent(.devin, reason: nil)).contains(AgentProvider.devin.displayName))
        XCTAssertTrue(SetupHookTest.message(for: .couldNotRun(.claude)).contains(AgentProvider.claude.displayName))
        XCTAssertTrue(SetupHookTest.message(for: .noEvent(.claude, reason: "Hooks missing")).contains("Hooks missing"))
    }

    // MARK: G4-H-2 Tiny flock

    func testFlockLookFollowsTheFiveMinuteWindow() {
        let now = Date(timeIntervalSince1970: 10_000)
        func member(installed: Bool, ago: TimeInterval?) -> ProvidersFlock.Member {
            ProvidersFlock.Member(provider: .claude, isInstalled: installed, lastEventAt: ago.map { now.addingTimeInterval(-$0) })
        }
        XCTAssertEqual(ProvidersFlock.look(for: member(installed: true, ago: 60), now: now), .recent)
        XCTAssertEqual(ProvidersFlock.look(for: member(installed: true, ago: 301), now: now), .quiet)
        XCTAssertEqual(ProvidersFlock.look(for: member(installed: true, ago: nil), now: now), .quiet)
        XCTAssertEqual(ProvidersFlock.look(for: member(installed: false, ago: 10), now: now), .notInstalled)
    }

    // MARK: G4-LS-2 Listening-port suggestions

    func testListeningPortsKeepsLocalDevServersOnly() {
        let output = """
        p1124
        crapportd
        f10
        n*:63101
        p1236
        cControlCenter
        f9
        n*:7000
        p4612
        cnode
        f12
        n127.0.0.1:5173
        f13
        n[::1]:5173
        p4700
        cpython3.13
        f3
        n127.0.0.1:8000
        p4800
        cpostgres
        f3
        n10.0.0.5:5432
        p4900
        cChrome
        f3
        n127.0.0.1:54245
        """
        XCTAssertEqual(ListeningPorts.parse(output), [
            ListeningPort(port: 5173, command: "node"),
            ListeningPort(port: 8000, command: "python3.13"),
        ])
        XCTAssertEqual(ListeningPorts.parse(output, limit: 1).map(\.port), [5173])
        XCTAssertEqual(ListeningPort(port: 3000, command: "node").url.absoluteString, "http://localhost:3000")
        XCTAssertTrue(ListeningPorts.isDesktopApp("Cursor Helper"))
        XCTAssertFalse(ListeningPorts.isDesktopApp("node"))
    }

    // MARK: G4-AP-1 Decision strip

    func testDecisionStripBucketsTheLastTwentyFourClockHours() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let now = Date(timeIntervalSince1970: 1_000_000 * 3600 + 1800) // half past an hour
        let thisHour = Date(timeIntervalSince1970: 1_000_000 * 3600)
        func record(_ time: Date, _ decision: ApprovalDecision) -> ApprovalRecord {
            ApprovalRecord(time: time, provider: .claude, sessionId: "s", cwd: "/tmp", tool: "Bash",
                           risk: .review, decision: decision, by: .user, summary: "Bash: ls")
        }
        let layout = DecisionStripLayout(records: [
            record(now, .allow),
            record(thisHour.addingTimeInterval(60), .deny),
            record(thisHour.addingTimeInterval(-23 * 3600), .allowRemember),
            record(thisHour.addingTimeInterval(-24 * 3600), .allow), // just outside
        ], now: now, calendar: calendar)
        XCTAssertEqual(layout.hours.count, 24)
        XCTAssertEqual(layout.hours[23].allowed, 1)
        XCTAssertEqual(layout.hours[23].denied, 1)
        XCTAssertEqual(layout.hours[0].allowed, 1)
        XCTAssertEqual(layout.allowedTotal, 2)
        XCTAssertEqual(layout.deniedTotal, 1)
        XCTAssertEqual(layout.marks.count, 3)
        XCTAssertEqual(DecisionStripLayout.hourIndex(atPosition: 0), 0)
        XCTAssertEqual(DecisionStripLayout.hourIndex(atPosition: 1), 23)
        XCTAssertEqual(DecisionStripLayout.hourIndex(atPosition: 0.5), 12)
    }

    // MARK: G4-PV-1 Ledger with receipts

    func testNetworkReceiptsSaySinceLaunchUntilAHostIsContacted() {
        let host = "receipts-\(UUID().uuidString).example"
        XCTAssertNil(NetworkReceipts.lastContact(host: host))
        XCTAssertEqual(NetworkReceipts.receipt(host: host, now: Date()), String(localized: "not since launch"))
        let sent = Date(timeIntervalSince1970: 1000)
        NetworkReceipts.note(URL(string: "https://\(host)/api"), at: sent)
        XCTAssertEqual(NetworkReceipts.lastContact(host: host), sent)
        XCTAssertNotEqual(NetworkReceipts.receipt(host: host, now: sent.addingTimeInterval(240)), String(localized: "not since launch"))
    }

    // MARK: G4-TG-2 Try before you pick

    func testTrialSwapsOnlyTheHoveredField() {
        var committed = ThemeOverrides()
        committed.accent = .orchid
        let trial = ThemeCustomizeSection.trial(committed, setting: \.avatar, to: AvatarStyle.orb)
        XCTAssertEqual(trial.avatar, .orb)
        XCTAssertEqual(trial.accent, .orchid)
        XCTAssertNil(ThemeCustomizeSection.trial(committed, setting: \.accent, to: nil).accent)

        let previewed = ResolvedTheme.resolve(pack: .night, overrides: trial)
        XCTAssertEqual(previewed.avatar, .orb)
        XCTAssertEqual(previewed.packId, ThemePack.night.id)
        XCTAssertEqual(ResolvedTheme.resolve(pack: .night, overrides: ThemeOverrides()).avatar, ThemePack.night.avatar)
    }
}

final class SetupHookTestFireTests: XCTestCase {
    func testFireHandsThePayloadToTheScriptOnStdin() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("SetupHookTestFire-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let output = directory.appendingPathComponent("stdin.json")
        let script = directory.appendingPathComponent("hook.sh")
        try "#!/bin/bash\ncat > \"\(output.path)\"\n".write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)

        let payload = SetupHookTest.payload(sessionId: SetupHookTest.sessionIdPrefix + "fire", cwd: "/tmp", provider: .claude)
        XCTAssertTrue(SetupHookTest.fire(script: script, payload: payload))

        let deadline = Date().addingTimeInterval(5)
        while (try? Data(contentsOf: output)) != payload, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.05)
        }
        XCTAssertEqual(try Data(contentsOf: output), payload)

        XCTAssertFalse(SetupHookTest.fire(script: directory.appendingPathComponent("missing.sh"), payload: payload))
    }
}
