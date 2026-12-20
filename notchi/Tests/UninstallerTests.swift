import Foundation
import XCTest
@testable import notchi

@MainActor
final class UninstallerTests: XCTestCase {
    private func makeAccount(key: String, directory: URL, isDefault: Bool = false) -> ClaudeAccount {
        ClaudeAccount(
            key: key,
            directory: directory,
            isDefault: isDefault,
            name: "Account",
            color: .orange,
            isNotchiEnabled: true
        )
    }

    func testCaptureModeRunsNoUninstallStepAndReportsSkipped() {
        var events: [String] = []
        let dir = URL(fileURLWithPath: "/tmp/uninstaller-capture/.claude", isDirectory: true)
        let account = makeAccount(key: ClaudeAccountStore.key(for: dir), directory: dir, isDefault: true)
        let home = URL(fileURLWithPath: "/tmp/uninstaller-capture-home", isDirectory: true)
        let dependencies = Uninstaller.Dependencies(
            refreshClaudeAccounts: { events.append("refresh"); return [account] },
            excludedAccountKeys: { [] },
            isClaudeHookInstalled: { _ in true },
            removeClaudeHooks: { _ in events.append("claude") },
            sharedHookScriptURL: { home },
            fileExists: { _ in true },
            removeFile: { _ in events.append("file") },
            setClaudeHooksDisabled: { events.append("claudeHooksDisabled") },
            isCodexInstalled: { true },
            uninstallCodex: { events.append("codex") },
            isDevinInstalled: { true },
            uninstallDevin: { events.append("devin") },
            isAntigravityConnected: { true },
            disconnectAntigravity: { events.append("antigravity") },
            stopServices: { events.append("stopServices") },
            deleteKeychainItem: { _, _ in events.append("keychain"); return true },
            applicationSupportDirectory: { home },
            cachesDirectory: { home },
            homeDirectory: { home },
            deleteDirectory: { _ in events.append("dir") },
            bundleIdentifier: { "com.ruban.notchi" },
            removeUserDefaultsDomain: { _ in events.append("defaults") }
        )
        let uninstaller = Uninstaller(dependencies: dependencies, captureMode: true)

        for report in [uninstaller.uninstall(), uninstaller.removeAllHooks()] {
            XCTAssertTrue(report.skippedInCaptureMode)
            XCTAssertTrue(report.removedItems.isEmpty)
            XCTAssertTrue(report.errors.isEmpty)
        }
        XCTAssertEqual(events, [])
    }

    func testUninstallRunsStepsInOrderAndNeverDeletesClaudeCodeCredentials() {
        var events: [String] = []
        let workDir = URL(fileURLWithPath: "/tmp/uninstaller-test/.claude-work", isDirectory: true)
        let personalDir = URL(fileURLWithPath: "/tmp/uninstaller-test/.claude-personal", isDirectory: true)
        let excludedDir = URL(fileURLWithPath: "/tmp/uninstaller-test/.claude-excluded", isDirectory: true)

        let work = makeAccount(key: ClaudeAccountStore.key(for: workDir), directory: workDir, isDefault: true)
        let personal = makeAccount(key: ClaudeAccountStore.key(for: personalDir), directory: personalDir)
        let excluded = makeAccount(key: ClaudeAccountStore.key(for: excludedDir), directory: excludedDir)

        let home = URL(fileURLWithPath: "/tmp/uninstaller-home", isDirectory: true)
        let appSupport = home.appendingPathComponent("Library/Application Support", isDirectory: true)
        let caches = home.appendingPathComponent("Library/Caches", isDirectory: true)
        let sharedScript = appSupport.appendingPathComponent("Notchi/hooks/notchi-hook.sh")

        let dependencies = Uninstaller.Dependencies(
            refreshClaudeAccounts: { [work, personal, excluded] },
            excludedAccountKeys: { [excluded.key] },
            isClaudeHookInstalled: { dir in dir != personalDir },
            removeClaudeHooks: { account in
                events.append("claude:\(account.key)")
            },
            sharedHookScriptURL: { sharedScript },
            fileExists: { url in
                [
                    sharedScript.path,
                    appSupport.appendingPathComponent("Notchi").path,
                    appSupport.appendingPathComponent("NotchDeck").path,
                    caches.appendingPathComponent("CostUsage").path,
                    home.appendingPathComponent(".notchi").path,
                    home.appendingPathComponent(".notchdeck").path,
                ].contains(url.path)
            },
            removeFile: { url in
                events.append("file:\(url.lastPathComponent)")
            },
            setClaudeHooksDisabled: {
                events.append("claudeHooksDisabled")
            },
            isCodexInstalled: { true },
            uninstallCodex: {
                events.append("codex")
            },
            isDevinInstalled: { true },
            uninstallDevin: {
                events.append("devin")
            },
            stopServices: {
                events.append("stopServices")
            },
            deleteKeychainItem: { service, account in
                XCTAssertNotEqual(service, "Claude Code-credentials")
                XCTAssertFalse(service.hasPrefix("Claude Code-credentials"))
                events.append("keychain:\(service):\(account)")
                return true
            },
            applicationSupportDirectory: { appSupport },
            cachesDirectory: { caches },
            homeDirectory: { home },
            deleteDirectory: { url in
                events.append("dir:\(url.lastPathComponent)")
            },
            bundleIdentifier: { "com.ruban.notchi" },
            removeUserDefaultsDomain: { domain in
                events.append("defaults:\(domain)")
            }
        )

        let report = Uninstaller(dependencies: dependencies).uninstall()

        XCTAssertTrue(report.succeeded)
        XCTAssertEqual(events, [
            "claude:\(work.key)",
            "file:notchi-hook.sh",
            "claudeHooksDisabled",
            "codex",
            "devin",
            "keychain:com.ruban.notchi:anthropicApiKey",
            "keychain:com.ruban.notchi:openAIApiKey",
            "keychain:com.ruban.notchi:devinCloudToken",
            "stopServices",
            "dir:Notchi",
            "dir:NotchDeck",
            "dir:CostUsage",
            "dir:.notchi",
            "dir:.notchdeck",
            "defaults:com.ruban.notchi",
        ])
    }

    func testUninstallContinuesAfterFailingStepsAndReportsAllErrors() {
        var events: [String] = []
        let workDir = URL(fileURLWithPath: "/tmp/uninstaller-fail/.claude", isDirectory: true)
        let work = makeAccount(key: ClaudeAccountStore.key(for: workDir), directory: workDir, isDefault: true)
        let home = URL(fileURLWithPath: "/tmp/uninstaller-fail-home", isDirectory: true)
        let appSupport = home.appendingPathComponent("Library/Application Support", isDirectory: true)
        let caches = home.appendingPathComponent("Library/Caches", isDirectory: true)

        enum TestError: LocalizedError {
            case boom
            var errorDescription: String? { "boom" }
        }

        let dependencies = Uninstaller.Dependencies(
            refreshClaudeAccounts: { [work] },
            excludedAccountKeys: { [] },
            isClaudeHookInstalled: { _ in true },
            removeClaudeHooks: { _ in
                events.append("claude")
                throw TestError.boom
            },
            sharedHookScriptURL: { appSupport.appendingPathComponent("Notchi/hooks/notchi-hook.sh") },
            fileExists: { url in
                url.lastPathComponent == "Notchi" || url.lastPathComponent == "CostUsage"
            },
            removeFile: { _ in },
            setClaudeHooksDisabled: { events.append("claudeHooksDisabled") },
            isCodexInstalled: { false },
            uninstallCodex: { XCTFail("Should not uninstall Codex when not installed") },
            isDevinInstalled: { false },
            uninstallDevin: { XCTFail("Should not uninstall Devin when not installed") },
            stopServices: { events.append("stopServices") },
            deleteKeychainItem: { _, account in
                events.append("keychain:\(account)")
                return account != "anthropicApiKey"
            },
            applicationSupportDirectory: { appSupport },
            cachesDirectory: { caches },
            homeDirectory: { home },
            deleteDirectory: { url in
                events.append("dir:\(url.lastPathComponent)")
                if url.lastPathComponent == "Notchi" {
                    throw TestError.boom
                }
            },
            bundleIdentifier: { "com.ruban.notchi" },
            removeUserDefaultsDomain: { domain in
                events.append("defaults:\(domain)")
            }
        )

        let report = Uninstaller(dependencies: dependencies).uninstall()

        XCTAssertFalse(report.succeeded)
        XCTAssertEqual(report.errors.count, 3)
        XCTAssertEqual(events, [
            "claude",
            "claudeHooksDisabled",
            "keychain:anthropicApiKey",
            "keychain:openAIApiKey",
            "keychain:devinCloudToken",
            "stopServices",
            "dir:Notchi",
            "dir:CostUsage",
            "defaults:com.ruban.notchi",
        ])
    }

    func testValidatedDirectoryPathsCheckExactFolderAndParent() {
        let appSupport = URL(fileURLWithPath: "/Users/someone/Library/Application Support", isDirectory: true)
        let caches = URL(fileURLWithPath: "/Users/someone/Library/Caches", isDirectory: true)
        let home = URL(fileURLWithPath: "/Users/someone", isDirectory: true)

        XCTAssertEqual(
            Uninstaller.validatedApplicationSupportNotchiURL(in: appSupport)?.lastPathComponent,
            "Notchi"
        )
        XCTAssertEqual(
            Uninstaller.validatedCachesCostUsageURL(in: caches)?.lastPathComponent,
            "CostUsage"
        )
        XCTAssertEqual(
            Uninstaller.validatedFallbackNotchiURL(in: home)?.lastPathComponent,
            ".notchi"
        )
        XCTAssertEqual(
            Uninstaller.validatedApplicationSupportNotchDeckURL(in: appSupport)?.lastPathComponent,
            "NotchDeck"
        )
        XCTAssertNil(Uninstaller.validatedApplicationSupportNotchDeckURL(in: nil))
        // Every cost ledger lives under the validated NotchDeck folder.
        let ledger = CostLedger.ledgerURL(forCacheFile: "claude-cache.json", applicationSupportDirectory: appSupport)
        XCTAssertTrue(ledger.path.hasPrefix(Uninstaller.validatedApplicationSupportNotchDeckURL(in: appSupport)!.path + "/"))
        XCTAssertNil(Uninstaller.validatedApplicationSupportNotchiURL(in: nil))
        XCTAssertNil(Uninstaller.validatedCachesCostUsageURL(in: nil))
    }

    func testCodexFeatureFlagRemovalDropsOnlyNotchDeckAddedFeaturesSection() {
        let addedByNotchDeck = """
        model = "gpt-5.4"

        [features]
        hooks = true
        """
        XCTAssertEqual(CodexHookInstaller.removeFeatureFlag(in: addedByNotchDeck), "model = \"gpt-5.4\"\n")

        let sharedFeaturesSection = """
        [features]
        hooks = true
        js_repl = false
        """
        XCTAssertEqual(
            CodexHookInstaller.removeFeatureFlag(in: sharedFeaturesSection),
            """
            [features]
            js_repl = false
            """
        )

        let otherSectionOnly = """
        [plugins.demo]
        hooks = true
        """
        XCTAssertEqual(CodexHookInstaller.removeFeatureFlag(in: otherSectionOnly), otherSectionOnly)
    }
}
