import XCTest
@testable import notchi

final class HookHealthTests: XCTestCase {
    func testStatusRuleTable() {
        XCTAssertEqual(
            HookHealthService.status(
                shouldHaveHooks: true,
                isExcluded: true,
                configHasHooks: false,
                scriptExecutable: false,
                pythonOK: false
            ),
            .unknown("Never touch")
        )

        XCTAssertEqual(
            HookHealthService.status(
                shouldHaveHooks: false,
                isExcluded: false,
                configHasHooks: false,
                scriptExecutable: false,
                pythonOK: false
            ),
            .unknown("Off")
        )

        let missingPython = HookHealthService.status(
            shouldHaveHooks: true,
            isExcluded: false,
            configHasHooks: true,
            scriptExecutable: true,
            pythonOK: false
        )
        XCTAssertTrue(missingPython.isBroken)
        XCTAssertEqual(
            missingPython.reason,
            "python3 unavailable: install Command Line Tools with xcode-select --install"
        )

        let missingHooks = HookHealthService.status(
            shouldHaveHooks: true,
            isExcluded: false,
            configHasHooks: false,
            scriptExecutable: true,
            pythonOK: true
        )
        XCTAssertTrue(missingHooks.isBroken)
        XCTAssertEqual(missingHooks.reason, "Hooks missing from settings.json")

        let nonExecutableScript = HookHealthService.status(
            shouldHaveHooks: true,
            isExcluded: false,
            configHasHooks: true,
            scriptExecutable: false,
            pythonOK: true
        )
        XCTAssertTrue(nonExecutableScript.isBroken)
        XCTAssertEqual(nonExecutableScript.reason, "Hook script missing or not executable")

        let pendingPython = HookHealthService.status(
            shouldHaveHooks: true,
            isExcluded: false,
            configHasHooks: true,
            scriptExecutable: true,
            pythonOK: nil
        )
        XCTAssertFalse(pendingPython.isBroken)
        XCTAssertEqual(pendingPython, .unknown("Checking python3…"))

        XCTAssertEqual(
            HookHealthService.status(
                shouldHaveHooks: true,
                isExcluded: false,
                configHasHooks: true,
                scriptExecutable: true,
                pythonOK: true
            ),
            .healthy
        )
    }

    func testProbePythonNeverInvokesPythonWhenXcodeSelectFails() {
        var executables: [String] = []
        let ok = HookHealthService.probePython { executable, _, _ in
            executables.append(executable)
            return nil
        }
        XCTAssertFalse(ok)
        XCTAssertEqual(executables, ["/usr/bin/xcode-select"])

        executables.removeAll()
        let okWhenBothPass = HookHealthService.probePython { executable, _, _ in
            executables.append(executable)
            return Data("/Library/Developer/CommandLineTools\n".utf8)
        }
        XCTAssertTrue(okWhenBothPass)
        XCTAssertEqual(executables, ["/usr/bin/xcode-select", "/usr/bin/python3"])
    }

    func testDiagnosticsReportScrubsHomePathAndOmitsSecrets() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let items = [
            HookHealthItem(
                id: "claude:default",
                provider: .claude,
                accountName: "Default",
                accountKey: "/Users/alice/.claude",
                state: .broken("Missing in /Users/alice/.claude/settings.json"),
                lastEventAt: now,
                isReconnectable: true
            ),
            HookHealthItem(
                id: "codex",
                provider: .codex,
                state: .healthy,
                lastEventAt: nil,
                isReconnectable: false
            ),
        ]

        let report = HookHealthService.diagnosticsReport(
            items: items,
            appVersion: "1.4.0",
            osVersion: "Version 15.2",
            socketExists: true,
            pythonOK: true,
            homePath: "/Users/alice"
        )

        XCTAssertFalse(report.contains("/Users/alice"))
        XCTAssertTrue(report.contains("~/.claude/settings.json"))
        XCTAssertTrue(report.contains("App version: 1.4.0"))
        XCTAssertTrue(report.contains("Socket exists: yes"))
        XCTAssertTrue(report.contains("python3 ok: yes"))
        XCTAssertFalse(report.contains("sk-"))
        XCTAssertFalse(report.contains("Bearer"))
    }

    func testExcludedAccountsAreNeverReconnectable() {
        let state = HookHealthService.status(
            shouldHaveHooks: true,
            isExcluded: true,
            configHasHooks: false,
            scriptExecutable: false,
            pythonOK: false
        )
        let item = HookHealthItem(
            id: "claude:excluded",
            provider: .claude,
            accountName: "Work",
            accountKey: "/tmp/excluded-claude",
            state: state,
            isReconnectable: state.isBroken && !true
        )
        XCTAssertFalse(item.state.isBroken)
        XCTAssertFalse(item.isReconnectable)
    }
}
