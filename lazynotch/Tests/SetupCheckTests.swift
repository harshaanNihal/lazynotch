import XCTest
@testable import lazynotch

final class SetupCheckTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func item(_ provider: AgentProvider, _ state: HookHealthState = .healthy, account: String? = nil,
                      connected: Bool = true, pythonMissing: Bool = false) -> HookHealthItem {
        HookHealthItem(id: provider.rawValue + (account ?? ""), provider: provider, accountName: account, state: state,
                       isPythonMissing: pythonMissing, isConnected: connected)
    }

    private func rows(_ agents: [HookHealthItem], codex: CodexHookReadiness? = .approved, events: [AgentProvider: Date] = [:],
                      python: Bool? = true, socket: Bool = true, permissions: [SetupCheck.Permission] = []) -> [SetupCheck.Row] {
        SetupCheck.rows(SetupCheck.Inputs(agents: agents, codex: codex, lastEventAt: events, pythonOK: python,
                                          isListening: socket, permissions: permissions, now: now, locale: Locale(identifier: "en_US")))
    }

    private func agent(_ rows: [SetupCheck.Row]) -> SetupCheck.Row { rows.first { $0.group == .agents }! }

    func testAConnectedAgentWorksAndAnEventIsOnlyCountedSinceLaunch() {
        let quiet = agent(rows([item(.claude)]))
        XCTAssertEqual(quiet.status, .works)
        XCTAssertEqual(quiet.detail, "No events since lazyNotch opened")
        XCTAssertNil(quiet.fix)

        let heard = agent(rows([item(.claude)], events: [.claude: now.addingTimeInterval(-240)]))
        XCTAssertEqual(heard.title, "Claude Code sends events")
        XCTAssertTrue(heard.when?.contains("4") == true, heard.when ?? "")
    }

    func testSeveralClaudeAccountsAreNamedAndShareNoEventTime() {
        let result = rows([item(.claude, account: "claude"), item(.claude, account: "claude-team")], events: [.claude: now])
        XCTAssertEqual(result.filter { $0.group == .agents }.map(\.title), ["Claude Code · claude is connected", "Claude Code · claude-team is connected"])
        XCTAssertNil(result.first?.detail)
    }

    func testBrokenHooksOfferReconnectAndOffAccountsAreLeftOut() {
        let result = rows([item(.claude, .broken("Hook script missing")), item(.devin, .unknown("Off"), connected: false)])
        XCTAssertEqual(result.filter { $0.group == .agents }.count, 1)
        XCTAssertEqual(agent(result).status, .problem)
        XCTAssertEqual(agent(result).fix, .reconnect("claude"))
    }

    func testNoConnectedAgentAsksForSetup() {
        XCTAssertEqual(agent(rows([item(.claude, .unknown("Off"), connected: false)])).fix, .runSetup)
    }

    func testEveryCodexReadiness() {
        let expected: [(CodexHookReadiness?, SetupCheck.Status, SetupCheck.Fix?)] = [
            (.approved, .works, nil), (.needsApproval, .problem, .codexSteps), (.disabled, .problem, .codexSteps),
            (.notRegistered, .problem, .reconnect("codex")), (.unverified, .neutral, .codexSteps), (nil, .checking, nil),
        ]
        for (readiness, status, fix) in expected {
            let row = agent(rows([item(.codex)], codex: readiness))
            XCTAssertEqual(row.status, status, String(describing: readiness))
            XCTAssertEqual(row.fix, fix, String(describing: readiness))
        }
        // An event proves the hook runs when the check itself can't say.
        for readiness in [CodexHookReadiness.unverified, nil] {
            XCTAssertEqual(agent(rows([item(.codex)], codex: readiness, events: [.codex: now])).status, .works)
        }
    }

    func testMissingPythonIsOneProblemNotOnePerAgent() {
        let broken = item(.claude, .broken("python3 unavailable"), pythonMissing: true)
        let result = rows([broken, item(.devin, .broken("python3 unavailable"), pythonMissing: true)], python: false)
        XCTAssertEqual(SetupCheck.summary(result), SetupCheck.Summary(works: 1, needsYou: 1))
        XCTAssertEqual(result.first { $0.id == "python" }?.fix, .docs("connection"))
    }

    func testCheckingCountsAsNeitherAndAMissingSocketIsAProblem() {
        let result = rows([item(.claude, .unknown("Checking python3…"))], python: nil, socket: false)
        XCTAssertEqual(result.map(\.status), [.checking, .checking, .problem])
        XCTAssertEqual(SetupCheck.summary(result), SetupCheck.Summary(works: 0, needsYou: 1))
    }

    func testEveryPermissionState() {
        let expected: [(SetupCheck.Permission, SetupCheck.Status, SetupCheck.Fix?)] = [
            (.calendar(.granted), .works, nil), (.calendar(.denied), .problem, .settings(.calendars)), (.calendar(.notAsked), .neutral, nil),
            (.reminders(.granted), .works, nil), (.reminders(.denied), .problem, .settings(.reminders)), (.reminders(.notAsked), .neutral, nil),
            (.accessibility(trusted: true), .works, nil), (.accessibility(trusted: false), .problem, .settings(.accessibility)),
            (.musicAutomation(refused: true), .neutral, .settings(.automation)), (.musicAutomation(refused: false), .neutral, nil),
            (.terminalAutomation(refused: true), .neutral, .settings(.automation)), (.terminalAutomation(refused: false), .neutral, nil),
            (.screenshotFolder(.opened), .neutral, nil), (.screenshotFolder(.refused), .neutral, .settings(.filesAndFolders)),
            (.screenshotFolder(.missing), .neutral, nil), (.screenshotFolder(.notTried), .neutral, nil),
        ]
        for (permission, status, fix) in expected {
            let row = rows([item(.claude)], permissions: [permission]).last!
            XCTAssertEqual(row.group, .permissions)
            XCTAssertEqual(row.status, status, String(describing: permission))
            XCTAssertEqual(row.fix, fix, String(describing: permission))
        }
    }

    @MainActor
    func testNothingSwitchedOnReadsNoPermission() {
        let suite = "com.lazynotch.app.tests.setupcheck.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(false, forKey: AppSettings.controlTerminalTabsKey)
        XCTAssertEqual(ExtensionPermissions.current(in: defaults), [])
    }

    func testDocsActionOpensTroubleshootingAtTheAnchor() {
        XCTAssertEqual(SetupCheck.Fix.docs("connection").docsURL?.absoluteString,
                       "https://harshaannihal.github.io/lazynotch/docs/troubleshooting.html#connection")
        XCTAssertNil(SetupCheck.Fix.codexSteps.docsURL)
    }
    func testOneWorkingThingIsSingular() {
        func text(_ works: Int, _ needsYou: Int) -> String {
            SetupCheckView.summaryText(SetupCheck.Summary(works: works, needsYou: needsYou))
        }
        XCTAssertEqual(text(1, 0), "1 of 1 works.")
        XCTAssertEqual(text(1, 2), "1 of 3 works. 2 need you.")
        XCTAssertEqual(text(2, 1), "2 of 3 work. 1 needs you.")
    }

    func testAProblemRowIsNotReadAsWaiting() {
        XCTAssertEqual(SetupCheckView.statusWord(.problem), "Needs attention")
    }

    func testPermissionRowsNameExtensionsAsTheSetupListDoes() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("lazynotch/Localizable.xcstrings")
        let catalog = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        let strings = try XCTUnwrap(catalog["strings"] as? [String: [String: Any]])
        func value(_ key: String, _ locale: String) throws -> String {
            let localizations = try XCTUnwrap(strings[key]?["localizations"] as? [String: [String: Any]], key)
            let unit = try XCTUnwrap(localizations[locale]?["stringUnit"] as? [String: Any], "\(key) \(locale)")
            return try XCTUnwrap(unit["value"] as? String)
        }
        let pairs = [
            ("Calendar, for Day", "Day · calendar & focus"), ("Reminders, for Day", "Day · calendar & focus"),
            ("Automation, for Music", "Music · now playing"), ("Screenshot folder, for Screens", "Screens · screenshots"),
        ]
        for locale in ["ja", "ko", "vi", "zh-Hans", "zh-Hant"] {
            for (row, section) in pairs {
                let name = try XCTUnwrap(value(section, locale).components(separatedBy: " · ").first)
                XCTAssertTrue(try value(row, locale).contains(name), "\(row) \(locale) should say \(name)")
            }
        }
    }
}
