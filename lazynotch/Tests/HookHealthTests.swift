import XCTest
@testable import lazynotch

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

    func testPythonRecheckPolicyRetriesFailuresSoonerThanSuccesses() {
        let checked = Date(timeIntervalSince1970: 1_000)
        func should(_ ok: Bool?, after seconds: TimeInterval, force: Bool = false) -> Bool {
            HookHealthService.shouldProbePython(
                ok: ok, checkedAt: ok == nil ? nil : checked, now: checked.addingTimeInterval(seconds), force: force
            )
        }
        XCTAssertTrue(should(nil, after: 0))
        // Failed: the Command Line Tools may have been installed since, so look again soon.
        XCTAssertFalse(should(false, after: 5))
        XCTAssertTrue(should(false, after: HookHealthService.pythonFailedTTL))
        // Working: trusted for a long while, so frequent refreshes stay free.
        XCTAssertFalse(should(true, after: HookHealthService.pythonFailedTTL * 2))
        XCTAssertTrue(should(true, after: HookHealthService.pythonOKTTL))
        // Reconnect always re-checks.
        XCTAssertTrue(should(false, after: 1, force: true))
        XCTAssertTrue(should(true, after: 1, force: true))
    }

    @MainActor
    func testReconnectClearsPythonMissingOnceItIsInstalled() async {
        let service = HookHealthService()
        service.recheckPythonIfNeeded(refreshAfter: false, probe: { false })
        // Up to 30 s: GitHub's runners can stall for longer than 2.
        for _ in 0..<1500 where service.pythonOK != false { try? await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(service.pythonOK, false)

        // The failure is fresh, so a plain refresh doesn't probe again.
        service.recheckPythonIfNeeded(refreshAfter: false, probe: { true })
        XCTAssertEqual(service.pythonOK, false)

        // Forced (Reconnect): the new result replaces the cached one.
        service.recheckPythonIfNeeded(force: true, refreshAfter: false, probe: { true })
        for _ in 0..<1500 where service.pythonOK != true { try? await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(service.pythonOK, true)
    }

    func testBrokenBannerAndEmptyStateNameTheProviderAndReason() {
        func broken(_ provider: AgentProvider, _ reason: String, id: String) -> HookHealthItem {
            HookHealthItem(id: id, provider: provider, state: .broken(reason), isReconnectable: true)
        }
        let codex = broken(.codex, "Hooks missing from settings.json", id: "codex")
        let devin = broken(.devin, "Hook script missing or not executable", id: "devin")
        let claudeA = broken(.claude, "x", id: "claude:a")
        let claudeB = broken(.claude, "x", id: "claude:b")

        XCTAssertEqual(HookBrokenBanner.providerNames(for: [codex]), AgentProvider.codex.displayName)
        XCTAssertEqual(
            HookBrokenBanner.providerNames(for: [claudeA, claudeB]),
            AgentProvider.claude.displayName,
            "Two broken Claude accounts name Claude once"
        )
        let noPython = HookHealthItem(id: "claude:p", provider: .claude, state: .broken("python3 missing"), isReconnectable: true, isPythonMissing: true)
        XCTAssertEqual(HookBrokenBanner.content(for: [codex]), .hooksNotReporting)
        XCTAssertEqual(HookBrokenBanner.content(for: [codex, noPython]), .commandLineToolsMissing)
        XCTAssertNil(FleetEmptyState.brokenSubtitle(for: []))
        let single = FleetEmptyState.brokenSubtitle(for: [codex])
        XCTAssertEqual(single, "\(AgentProvider.codex.displayName): Hooks missing from settings.json")
        XCTAssertTrue(FleetEmptyState.brokenSubtitle(for: [codex, devin])?.hasSuffix("(+1 more)") == true)
    }
}

@MainActor
final class HookHealthNoteEventTests: XCTestCase {
    private func item(_ state: HookHealthState) -> HookHealthItem {
        HookHealthItem(id: "codex", provider: .codex, state: state)
    }

    func testHealthyProviderEventsNeverRefresh() {
        let service = HookHealthService()
        var refreshes = 0
        service.refreshOverride = { refreshes += 1 }
        service.setStatusesForTesting([item(.healthy)])
        let t = Date(timeIntervalSince1970: 1_000)
        for i in 0..<100 { service.noteEvent(from: .codex, at: t.addingTimeInterval(Double(i))) }
        XCTAssertEqual(refreshes, 0)
        XCTAssertEqual(service.lastEventAtByProvider[.codex], t.addingTimeInterval(99), "last event still advances")
    }

    func testBrokenProviderEventRefreshesSoItCanRecover() {
        let service = HookHealthService()
        var refreshes = 0
        service.refreshOverride = { refreshes += 1 }
        service.setStatusesForTesting([item(.broken("x"))])
        service.noteEvent(from: .codex)
        service.noteEvent(from: .devin)
        XCTAssertEqual(refreshes, 1, "only the broken provider's event refreshes")
    }

    func testSetupsOwnTestEventIsNotAnEventFromTheAgent() {
        let service = HookHealthService()
        service.noteEvent(from: .codex, rawSessionId: SetupHookTest.sessionIdPrefix + "1")
        XCTAssertNil(service.lastEventAtByProvider[.codex])
        service.noteEvent(from: .codex, rawSessionId: "real-session")
        XCTAssertNotNil(service.lastEventAtByProvider[.codex])
    }

    func testDiagnosticsUseLatestEventTime() {
        let service = HookHealthService()
        service.setStatusesForTesting([item(.healthy)])
        service.noteEvent(from: .codex, at: Date(timeIntervalSince1970: 0))
        XCTAssertFalse(service.diagnosticsReport().contains("last event: never"))
    }
}
