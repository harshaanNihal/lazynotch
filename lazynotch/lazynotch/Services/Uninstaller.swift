import Foundation

struct UninstallReport: Equatable, Sendable {
    var removedItems: [String] = []
    var errors: [String] = []
    /// A capture build (sample data only) never edits the owner's configs or deletes their data.
    var skippedInCaptureMode = false

    var succeeded: Bool { errors.isEmpty }
}

struct Uninstaller {
    typealias HookAccountAction = @MainActor (ClaudeAccount) throws -> Void
    typealias StepAction = @MainActor () throws -> Void
    typealias KeychainDeleteAction = @MainActor (_ service: String, _ account: String) throws -> Bool
    typealias DirectoryDeleteAction = @MainActor (_ url: URL) throws -> Void

    struct Dependencies {
        var refreshClaudeAccounts: @MainActor () -> [ClaudeAccount]
        var excludedAccountKeys: @MainActor () -> Set<String>
        var isClaudeHookInstalled: @MainActor (URL) -> Bool
        var removeClaudeHooks: HookAccountAction
        var sharedHookScriptURL: () -> URL
        var fileExists: (URL) -> Bool
        var removeFile: (URL) throws -> Void
        var setClaudeHooksDisabled: @MainActor () -> Void

        var isCodexInstalled: @MainActor () -> Bool
        var uninstallCodex: StepAction
        var isDevinInstalled: @MainActor () -> Bool
        var uninstallDevin: StepAction
        // Off by default, like Antigravity below: a test's fake dependencies never reach the real ~/.cursor.
        var hasCursorHooks: @MainActor () -> Bool = { false }
        var uninstallCursor: StepAction = {}
        var cursorBackupURL: () -> URL? = { nil }
        /// OpenCode, Gemini CLI and Copilot CLI. Empty by default for the same reason.
        var cliHooks: () -> [CLIHookInstaller] = { [] }
        var uninstallCLI: @MainActor (CLIHookInstaller) throws -> Void = { $0.uninstall() }
        // Off by default so a test's fake dependencies never reach the real Antigravity settings.
        var isAntigravityConnected: @MainActor () -> Bool = { false }
        var disconnectAntigravity: StepAction = {}

        var commandLineToolURL: () -> URL? = { nil }

        var stopServices: StepAction
        var deleteKeychainItem: KeychainDeleteAction
        var applicationSupportDirectory: () -> URL?
        var cachesDirectory: () -> URL?
        var homeDirectory: () -> URL
        var deleteDirectory: DirectoryDeleteAction
        var bundleIdentifier: () -> String?
        var removeUserDefaultsDomain: @MainActor (String) throws -> Void

        @MainActor static var live: Dependencies {
            Dependencies(
                refreshClaudeAccounts: {
                    ClaudeAccountStore.shared.refresh()
                    return ClaudeAccountStore.shared.accounts
                },
                excludedAccountKeys: { ClaudeAccountStore.excludedKeys() },
                isClaudeHookInstalled: { HookInstaller.isHookInstalled(inAccount: $0) },
                removeClaudeHooks: { account in
                    if !ClaudeAccountStore.shared.setLazyNotchEnabled(false, for: account) {
                        throw UninstallError.stepFailed("Failed to remove hooks from \(Self.abbreviate(account.directory.appendingPathComponent("settings.json")))")
                    }
                },
                sharedHookScriptURL: { HookInstaller.sharedHookScriptURL() },
                fileExists: { FileManager.default.fileExists(atPath: $0.path) },
                removeFile: { try FileManager.default.removeItem(at: $0) },
                setClaudeHooksDisabled: { AppSettings.setHooksEnabled(false, for: .claude) },
                isCodexInstalled: { IntegrationCoordinator.shared.isInstalled(for: .codex) },
                uninstallCodex: {
                    CodexHookInstaller.uninstall()
                    CodexHookInstaller.removeAddedFeatureFlagIfNeeded()
                    AppSettings.setHooksEnabled(false, for: .codex)
                },
                isDevinInstalled: { IntegrationCoordinator.shared.isInstalled(for: .devin) },
                uninstallDevin: {
                    DevinHookInstaller.uninstall()
                    AppSettings.setHooksEnabled(false, for: .devin)
                },
                hasCursorHooks: { CursorHookInstaller.hasLeftovers() },
                uninstallCursor: {
                    CursorHookInstaller.uninstall()
                    AppSettings.setHooksEnabled(false, for: .cursor)
                },
                cursorBackupURL: { CursorHookInstaller.removableBackupURL() },
                cliHooks: { AgentProvider.optIn.compactMap { CLIHookInstaller($0) } },
                uninstallCLI: { hooks in
                    hooks.uninstall()
                    AppSettings.setHooksEnabled(false, for: hooks.provider)
                },
                isAntigravityConnected: {
                    let statusline = AntigravityStatusline()
                    return statusline.isInstalled || FileManager.default.fileExists(atPath: statusline.backupURL.path)
                },
                disconnectAntigravity: {
                    let statusline = AntigravityStatusline()
                    try statusline.disconnect()
                    // Only once the statusLine is back, so a failed restore keeps its safety copy.
                    statusline.removeBackup()
                },
                commandLineToolURL: { CommandLineTool.installed() },
                stopServices: {
                    IntegrationCoordinator.shared.stop()
                    ClaudeUsageServices.shared.stopPolling()
                    CodexUsageService.shared.stopPolling()
                    DevinUsageService.shared.stopPolling()
                    DevinCloudService.shared.stopPolling()
                    // Off extensions never built their singletons; don't build them just to stop them.
                    if ExtensionID.rewrite.isOn() || ExtensionID.clipboard.isOn() { ClipboardHistory.shared.stop() }
                    if ExtensionID.spend.isOn() {
                        CostHistoryStore.shared.stop()
                        CostHistoryStore.sharedCodex.stop()
                        CostHistoryStore.sharedDevin.stop()
                    }
                    AntigravityUsageStore.shared.stop()
                    for id in [ExtensionID.shelf, .phone, .controls, .timers, .search] { Extensions.feature(id)?.deactivate() }
                },
                deleteKeychainItem: { service, account in
                    KeychainManager.deleteItem(service: service, account: account)
                },
                applicationSupportDirectory: {
                    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                },
                cachesDirectory: {
                    FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
                },
                homeDirectory: { FileManager.default.homeDirectoryForCurrentUser },
                deleteDirectory: { try FileManager.default.removeItem(at: $0) },
                bundleIdentifier: { Bundle.main.bundleIdentifier },
                removeUserDefaultsDomain: { domain in
                    UserDefaults.standard.removePersistentDomain(forName: domain)
                }
            )
        }

        static func abbreviate(_ url: URL) -> String {
            (url.path as NSString).abbreviatingWithTildeInPath
        }
    }

    enum UninstallError: LocalizedError {
        case stepFailed(String)

        var errorDescription: String? {
            switch self {
            case .stepFailed(let message): message
            }
        }
    }

    private let dependencies: Dependencies
    private let captureMode: Bool

    @MainActor
    init(dependencies: Dependencies = .live, captureMode: Bool = CaptureMode.isOn) {
        self.dependencies = dependencies
        self.captureMode = captureMode
    }

    @MainActor
    @discardableResult
    func removeAllHooks() -> UninstallReport {
        var report = UninstallReport()
        guard !captureMode else { return UninstallReport(skippedInCaptureMode: true) }
        performHookRemoval(into: &report)
        return report
    }

    @MainActor
    @discardableResult
    func uninstall() -> UninstallReport {
        var report = UninstallReport()
        guard !captureMode else { return UninstallReport(skippedInCaptureMode: true) }

        // 1. Remove hooks only from non-excluded accounts and providers that have lazyNotch hooks.
        performHookRemoval(into: &report)
        // Full uninstall only: removing hooks alone keeps the user's copies of the files lazyNotch edited.
        for backup in [dependencies.cursorBackupURL()].compactMap({ $0 }) + dependencies.cliHooks().compactMap(\.backupURL) {
            let backupPath = Dependencies.abbreviate(backup)
            runStep(label: "Delete \(backupPath)", removedItem: backupPath, into: &report) {
                try dependencies.removeFile(backup)
            }
        }

        if let command = dependencies.commandLineToolURL() {
            let path = Dependencies.abbreviate(command)
            runStep(label: "Delete \(path)", removedItem: path, into: &report) { try dependencies.removeFile(command) }
        }

        // 2. Delete lazyNotch's own Keychain items only (never "Claude Code-credentials").
        performKeychainCleanup(into: &report)

        // 3. Stop socket server and delete ~/Library/Application Support/lazyNotch/ and NotchDeck/, ~/Library/Caches/CostUsage/ and Notchfly/, ~/.lazynotch/.
        runStep(label: "Stop background services", into: &report) {
            try dependencies.stopServices()
        }
        performDirectoryCleanup(into: &report)

        // 4. Remove the app's UserDefaults domain.
        if let bundleID = dependencies.bundleIdentifier(), !bundleID.isEmpty {
            runStep(
                label: "Remove preferences (\(bundleID))",
                removedItem: String(localized: "Preferences (\(bundleID))"),
                into: &report
            ) {
                try dependencies.removeUserDefaultsDomain(bundleID)
            }
        }

        return report
    }

    @MainActor
    private func performHookRemoval(into report: inout UninstallReport) {
        let excluded = dependencies.excludedAccountKeys()
        let accounts = dependencies.refreshClaudeAccounts()
        for account in accounts where !excluded.contains(account.key) {
            guard dependencies.isClaudeHookInstalled(account.directory) else { continue }
            let settingsPath = Dependencies.abbreviate(account.directory.appendingPathComponent("settings.json"))
            runStep(label: "Remove Claude hooks (\(settingsPath))", removedItem: settingsPath, into: &report) {
                try dependencies.removeClaudeHooks(account)
            }
        }

        let sharedScript = dependencies.sharedHookScriptURL()
        if dependencies.fileExists(sharedScript) {
            let scriptPath = Dependencies.abbreviate(sharedScript)
            runStep(label: "Remove shared hook script (\(scriptPath))", removedItem: scriptPath, into: &report) {
                try dependencies.removeFile(sharedScript)
            }
        }
        dependencies.setClaudeHooksDisabled()

        if dependencies.isCodexInstalled() {
            let codexPath = Dependencies.abbreviate(CodexHookInstaller.hooksJSONURL)
            runStep(label: "Remove Codex hooks (\(codexPath))", removedItem: codexPath, into: &report) {
                try dependencies.uninstallCodex()
            }
        }

        if dependencies.isDevinInstalled() {
            let devinPath = Dependencies.abbreviate(DevinHookInstaller.configURL)
            runStep(label: "Remove Devin hooks (\(devinPath))", removedItem: devinPath, into: &report) {
                try dependencies.uninstallDevin()
            }
        }

        if dependencies.hasCursorHooks() {
            let cursorPath = Dependencies.abbreviate(CursorHookInstaller.configURL())
            runStep(label: "Remove Cursor hooks (\(cursorPath))", removedItem: cursorPath, into: &report) {
                try dependencies.uninstallCursor()
            }
        }

        for hooks in dependencies.cliHooks() where hooks.hasLeftovers {
            let path = Dependencies.abbreviate(hooks.configURL)
            runStep(label: "Remove \(hooks.provider.displayName) hooks (\(path))", removedItem: path, into: &report) {
                try dependencies.uninstallCLI(hooks)
            }
        }

        if dependencies.isAntigravityConnected() {
            let antigravityPath = Dependencies.abbreviate(AntigravityStatusline().settingsURL)
            runStep(label: "Restore Antigravity statusline (\(antigravityPath))", removedItem: antigravityPath, into: &report) {
                try dependencies.disconnectAntigravity()
            }
        }
    }

    @MainActor
    private func performKeychainCleanup(into report: inout UninstallReport) {
        let service = LegacyCleanup.legacyKeychainService
        var removedAny = false
        for account in LegacyCleanup.legacyKeychainAccounts
            + [KeychainManager.devinCloudTokenAccount, KeychainManager.claudeAPIKeyAccount, KeychainManager.telegramKeyAccount, KeychainManager.telegramChatAccount] {
            if runStep(label: "Delete Keychain item (\(service): \(account))", into: &report, {
                let ok = try dependencies.deleteKeychainItem(service, account)
                if !ok {
                    throw UninstallError.stepFailed("Keychain delete failed for \(account)")
                }
            }) {
                removedAny = true
            }
        }
        if removedAny {
            report.removedItems.append(String(localized: "Keychain items (\(service))"))
        }
    }

    @MainActor
    private func performDirectoryCleanup(into report: inout UninstallReport) {
        let targets = [
            Self.validatedApplicationSupportLazyNotchURL(in: dependencies.applicationSupportDirectory()),
            Self.validatedApplicationSupportNotchDeckURL(in: dependencies.applicationSupportDirectory()),
            Self.validatedCachesCostUsageURL(in: dependencies.cachesDirectory()),
            Self.validatedCachesNotchflyURL(in: dependencies.cachesDirectory()),
            Self.validatedFallbackLazyNotchURL(in: dependencies.homeDirectory()),
            Self.validatedChildURL(named: ".notchdeck", in: dependencies.homeDirectory()),
        ].compactMap { $0 }

        for url in targets where dependencies.fileExists(url) {
            let displayPath = Dependencies.abbreviate(url)
            runStep(label: "Delete \(displayPath)", removedItem: displayPath, into: &report) {
                try dependencies.deleteDirectory(url)
            }
        }
    }

    @MainActor
    @discardableResult
    private func runStep(
        label: String,
        removedItem: String? = nil,
        into report: inout UninstallReport,
        _ work: () throws -> Void
    ) -> Bool {
        do {
            try work()
            if let removedItem {
                report.removedItems.append(removedItem)
            }
            return true
        } catch {
            report.errors.append("\(label): \(error.localizedDescription)")
            return false
        }
    }

    // MARK: - Path Validation

    nonisolated static func validatedApplicationSupportLazyNotchURL(in applicationSupport: URL?) -> URL? {
        validatedChildURL(named: "lazyNotch", in: applicationSupport)
    }

    /// Holds the per-provider cost ledgers (`NotchDeck/CostLedger/`).
    nonisolated static func validatedApplicationSupportNotchDeckURL(in applicationSupport: URL?) -> URL? {
        validatedChildURL(named: "NotchDeck", in: applicationSupport)
    }

    nonisolated static func validatedCachesCostUsageURL(in caches: URL?) -> URL? {
        validatedChildURL(named: "CostUsage", in: caches)
    }

    /// Holds the link to the bundled media helper.
    nonisolated static func validatedCachesNotchflyURL(in caches: URL?) -> URL? {
        validatedChildURL(named: "Notchfly", in: caches)
    }

    nonisolated static func validatedFallbackLazyNotchURL(in home: URL) -> URL? {
        validatedChildURL(named: ".lazynotch", in: home)
    }

    nonisolated private static func validatedChildURL(named name: String, in parent: URL?) -> URL? {
        guard let parent else { return nil }
        let candidate = parent.appendingPathComponent(name, isDirectory: true)
        guard candidate.lastPathComponent == name,
              candidate.deletingLastPathComponent().standardizedFileURL == parent.standardizedFileURL else {
            return nil
        }
        return candidate
    }

    /// Config files on this Mac that currently contain lazyNotch hooks (abbreviated with `~`).
    @MainActor
    static func installedHookConfigPaths(
        accounts: [ClaudeAccount] = ClaudeAccountStore.shared.accounts,
        excludedKeys: Set<String> = ClaudeAccountStore.excludedKeys(),
        isClaudeHookInstalled: (URL) -> Bool = { HookInstaller.isHookInstalled(inAccount: $0) },
        isCodexInstalled: () -> Bool = { IntegrationCoordinator.shared.isInstalled(for: .codex) },
        isDevinInstalled: () -> Bool = { IntegrationCoordinator.shared.isInstalled(for: .devin) },
        isCursorInstalled: () -> Bool = { IntegrationCoordinator.shared.isInstalled(for: .cursor) },
        isCLIInstalled: (AgentProvider) -> Bool = { IntegrationCoordinator.shared.isInstalled(for: $0) }
    ) -> [String] {
        hookConfigPaths(
            accounts: accounts, excludedKeys: excludedKeys,
            isClaudeHookInstalled: isClaudeHookInstalled, isCodexInstalled: isCodexInstalled, isDevinInstalled: isDevinInstalled,
            isCursorInstalled: isCursorInstalled, isCLIInstalled: isCLIInstalled
        )
    }

    /// The same list with the real checks, callable off the main thread: it reads each config file.
    nonisolated static func scanInstalledHookConfigPaths(accounts: [ClaudeAccount], excludedKeys: Set<String>) -> [String] {
        hookConfigPaths(
            accounts: accounts, excludedKeys: excludedKeys,
            isClaudeHookInstalled: { HookInstaller.isHookInstalled(inAccount: $0) },
            isCodexInstalled: { IntegrationCoordinator.shared.isInstalled(for: .codex) },
            isDevinInstalled: { IntegrationCoordinator.shared.isInstalled(for: .devin) },
            isCursorInstalled: { IntegrationCoordinator.shared.isInstalled(for: .cursor) },
            isCLIInstalled: { IntegrationCoordinator.shared.isInstalled(for: $0) }
        )
    }

    nonisolated private static func hookConfigPaths(
        accounts: [ClaudeAccount],
        excludedKeys: Set<String>,
        isClaudeHookInstalled: (URL) -> Bool,
        isCodexInstalled: () -> Bool,
        isDevinInstalled: () -> Bool,
        isCursorInstalled: () -> Bool,
        isCLIInstalled: (AgentProvider) -> Bool
    ) -> [String] {
        var paths: [String] = []
        for account in accounts where !excludedKeys.contains(account.key) {
            if isClaudeHookInstalled(account.directory) {
                paths.append(Dependencies.abbreviate(account.directory.appendingPathComponent("settings.json")))
            }
        }
        if isCodexInstalled() {
            paths.append(Dependencies.abbreviate(CodexHookInstaller.hooksJSONURL))
        }
        if isDevinInstalled() {
            paths.append(Dependencies.abbreviate(DevinHookInstaller.configURL))
        }
        if isCursorInstalled() {
            paths.append(Dependencies.abbreviate(CursorHookInstaller.configURL()))
        }
        paths += AgentProvider.optIn.filter(isCLIInstalled).compactMap { CLIHookInstaller($0) }.map { Dependencies.abbreviate($0.configURL) }
        return paths
    }
}
