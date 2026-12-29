import Foundation
import XCTest
@testable import lazynotch

@MainActor
final class UninstallerTests: XCTestCase {
    private func makeAccount(key: String, directory: URL, isDefault: Bool = false) -> ClaudeAccount {
        ClaudeAccount(
            key: key,
            directory: directory,
            isDefault: isDefault,
            name: "Account",
            color: .orange,
            isLazyNotchEnabled: true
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
            bundleIdentifier: { "com.lazynotch.app" },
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
        let sharedScript = appSupport.appendingPathComponent("lazyNotch/hooks/lazynotch-hook.sh")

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
                    appSupport.appendingPathComponent("lazyNotch").path,
                    appSupport.appendingPathComponent("NotchDeck").path,
                    caches.appendingPathComponent("CostUsage").path,
                    home.appendingPathComponent(".lazynotch").path,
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
            bundleIdentifier: { "com.lazynotch.app" },
            removeUserDefaultsDomain: { domain in
                events.append("defaults:\(domain)")
            }
        )

        let report = Uninstaller(dependencies: dependencies).uninstall()

        XCTAssertTrue(report.succeeded)
        XCTAssertEqual(events, [
            "claude:\(work.key)",
            "file:lazynotch-hook.sh",
            "claudeHooksDisabled",
            "codex",
            "devin",
            "keychain:com.lazynotch.app:anthropicApiKey",
            "keychain:com.lazynotch.app:openAIApiKey",
            "keychain:com.lazynotch.app:devinCloudToken",
            "keychain:com.lazynotch.app:claudeAPIKey", "keychain:com.lazynotch.app:telegramBotKey", "keychain:com.lazynotch.app:telegramChat",
            "stopServices",
            "dir:lazyNotch",
            "dir:NotchDeck",
            "dir:CostUsage",
            "dir:.lazynotch",
            "dir:.notchdeck",
            "defaults:com.lazynotch.app",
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
            sharedHookScriptURL: { appSupport.appendingPathComponent("lazyNotch/hooks/lazynotch-hook.sh") },
            fileExists: { url in
                url.lastPathComponent == "lazyNotch" || url.lastPathComponent == "CostUsage"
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
                if url.lastPathComponent == "lazyNotch" {
                    throw TestError.boom
                }
            },
            bundleIdentifier: { "com.lazynotch.app" },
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
            "keychain:claudeAPIKey", "keychain:telegramBotKey", "keychain:telegramChat",
            "stopServices",
            "dir:lazyNotch",
            "dir:CostUsage",
            "defaults:com.lazynotch.app",
        ])
    }

    func testValidatedDirectoryPathsCheckExactFolderAndParent() {
        let appSupport = URL(fileURLWithPath: "/Users/someone/Library/Application Support", isDirectory: true)
        let caches = URL(fileURLWithPath: "/Users/someone/Library/Caches", isDirectory: true)
        let home = URL(fileURLWithPath: "/Users/someone", isDirectory: true)

        XCTAssertEqual(
            Uninstaller.validatedApplicationSupportLazyNotchURL(in: appSupport)?.lastPathComponent,
            "lazyNotch"
        )
        XCTAssertEqual(
            Uninstaller.validatedCachesCostUsageURL(in: caches)?.lastPathComponent,
            "CostUsage"
        )
        XCTAssertEqual(
            Uninstaller.validatedFallbackLazyNotchURL(in: home)?.lastPathComponent,
            ".lazynotch"
        )
        XCTAssertEqual(
            Uninstaller.validatedApplicationSupportNotchDeckURL(in: appSupport)?.lastPathComponent,
            "NotchDeck"
        )
        XCTAssertNil(Uninstaller.validatedApplicationSupportNotchDeckURL(in: nil))
        // Every cost ledger lives under the validated NotchDeck folder.
        let ledger = CostLedger.ledgerURL(forCacheFile: "claude-cache.json", applicationSupportDirectory: appSupport)
        XCTAssertTrue(ledger.path.hasPrefix(Uninstaller.validatedApplicationSupportNotchDeckURL(in: appSupport)!.path + "/"))
        XCTAssertNil(Uninstaller.validatedApplicationSupportLazyNotchURL(in: nil))
        XCTAssertNil(Uninstaller.validatedCachesCostUsageURL(in: nil))
    }

    func testUninstallRemovesOnlyTheNotchflyCacheFolderAndNotWhatItLinksTo() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("uninstall-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        let caches = root.appendingPathComponent("Caches")
        let notchfly = caches.appendingPathComponent("Notchfly")
        let neighbour = caches.appendingPathComponent("NotchflyOther")
        let helper = root.appendingPathComponent("App/MediaRemoteAdapter.framework")
        for url in [notchfly, neighbour, helper] {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        try FileManager.default.createSymbolicLink(
            at: notchfly.appendingPathComponent("MediaRemoteAdapter.framework"), withDestinationURL: helper)
        let nowhere = root.appendingPathComponent("nothing")
        let dependencies = Uninstaller.Dependencies(
            refreshClaudeAccounts: { [] }, excludedAccountKeys: { [] }, isClaudeHookInstalled: { _ in false },
            removeClaudeHooks: { _ in }, sharedHookScriptURL: { nowhere },
            fileExists: { FileManager.default.fileExists(atPath: $0.path) }, removeFile: { _ in },
            setClaudeHooksDisabled: {}, isCodexInstalled: { false }, uninstallCodex: {},
            isDevinInstalled: { false }, uninstallDevin: {}, stopServices: {},
            deleteKeychainItem: { _, _ in true }, applicationSupportDirectory: { nowhere },
            cachesDirectory: { caches }, homeDirectory: { nowhere },
            deleteDirectory: { try FileManager.default.removeItem(at: $0) },
            bundleIdentifier: { nil }, removeUserDefaultsDomain: { _ in }
        )

        let report = Uninstaller(dependencies: dependencies, captureMode: false).uninstall()

        XCTAssertTrue(report.succeeded)
        XCTAssertFalse(FileManager.default.fileExists(atPath: notchfly.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: neighbour.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: helper.path))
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

    func testUninstallRemovesCursorHooksAndTheBackupButRemovingHooksKeepsTheBackup() {
        var events: [String] = []
        let home = URL(fileURLWithPath: "/tmp/uninstaller-cursor-home", isDirectory: true)
        let backup = home.appendingPathComponent(".cursor/hooks.json.lazynotch-bak")
        var dependencies = Uninstaller.Dependencies(
            refreshClaudeAccounts: { [] },
            excludedAccountKeys: { [] },
            isClaudeHookInstalled: { _ in false },
            removeClaudeHooks: { _ in },
            sharedHookScriptURL: { home },
            fileExists: { _ in false },
            removeFile: { events.append("file:\($0.lastPathComponent)") },
            setClaudeHooksDisabled: {},
            isCodexInstalled: { false },
            uninstallCodex: {},
            isDevinInstalled: { false },
            uninstallDevin: {},
            stopServices: {},
            deleteKeychainItem: { _, _ in false },
            applicationSupportDirectory: { home },
            cachesDirectory: { home },
            homeDirectory: { home },
            deleteDirectory: { _ in },
            bundleIdentifier: { nil },
            removeUserDefaultsDomain: { _ in }
        )
        dependencies.hasCursorHooks = { true }
        dependencies.uninstallCursor = { events.append("cursor") }
        dependencies.cursorBackupURL = { backup }
        let uninstaller = Uninstaller(dependencies: dependencies, captureMode: false)

        uninstaller.removeAllHooks()
        XCTAssertEqual(events, ["cursor"])

        events = []
        uninstaller.uninstall()
        XCTAssertEqual(events, ["cursor", "file:hooks.json.lazynotch-bak"])
    }

}
