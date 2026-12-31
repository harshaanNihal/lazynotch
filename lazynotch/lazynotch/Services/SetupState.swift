import Foundation
import Observation

/// Tracks first-run onboarding state, launch hook-install gating, and pure hook config previews.
@MainActor
@Observable
final class SetupState {
    static let shared = SetupState()

    var isSetupShowing = false

    // Setup progress lives here, not in the view, so closing the panel mid-setup (the Codex /hooks trip) keeps it.
    var didConnect = false
    var connectedCodex = false
    var connectedProviders: [AgentProvider] = []
    /// Providers whose first real (non-test) hook event has landed since Connect.
    var heardFrom: Set<AgentProvider> = []
    var isRunningTest = false
    var testSessionId: String?
    var testOutcome: SetupHookTest.Outcome?

    var testCompleted: Bool {
        if case .received = testOutcome { return true }
        return false
    }

    func isAwake(_ provider: AgentProvider) -> Bool {
        if heardFrom.contains(provider) { return true }
        if case .received(provider) = testOutcome { return true }
        return false
    }

    func listenForEvents() {
        LazyNotchStateMachine.shared.onObservation = { [weak self] observation in
            self?.noteArrival(rawSessionId: observation.sessionKey.rawSessionId, provider: observation.sessionKey.provider)
        }
    }

    func noteArrival(rawSessionId: String, provider: AgentProvider) {
        guard SetupHookTest.isTestSession(rawSessionId) else {
            heardFrom.insert(provider)
            return
        }
        guard isRunningTest, rawSessionId == testSessionId else { return }
        isRunningTest = false
        testOutcome = .received(provider)
    }

    /// Setup finished or restarted: forget progress and stop listening.
    func resetProgress() {
        LazyNotchStateMachine.shared.onObservation = nil
        didConnect = false
        connectedCodex = false
        connectedProviders = []
        heardFrom = []
        isRunningTest = false
        testSessionId = nil
        testOutcome = nil
    }

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    struct HookPreview: Equatable {
        let files: [String]
        let fragment: String
    }

    /// Synchronous first-launch detection, called at the very top of `applicationDidFinishLaunching`
    /// before `AppSettings.registerDefaults()` and `LegacyCleanup.run()`.
    /// Returns whether onboarding should be shown (`!setupCompleted`).
    @discardableResult
    static func configureInitialState(
        in defaults: UserDefaults = .standard,
        bundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) -> Bool {
        if defaults.object(forKey: AppSettings.setupCompletedKey) != nil {
            ExtensionMigration.migrateExistingInstall(in: defaults)
            return !defaults.bool(forKey: AppSettings.setupCompletedKey)
        }

        let domain = bundleIdentifier.flatMap { defaults.persistentDomain(forName: $0) }
        let isNewInstall = domain == nil || domain?.isEmpty == true
        if isNewInstall {
            ExtensionMigration.markNewInstall(in: defaults)
            defaults.set(false, forKey: AppSettings.setupCompletedKey)
            return true
        } else {
            defaults.set(true, forKey: AppSettings.setupCompletedKey)
            ExtensionMigration.migrateExistingInstall(in: defaults)
            return false
        }
    }

    /// Marks first-run setup done and starts the services that were waiting on it.
    static func completeSetup(in defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: AppSettings.setupCompletedKey)
        SectionServices.startEnabled(defaults: defaults)
        Extensions.activateEnabled(in: defaults)
    }

    nonisolated static func shouldInstallHooksAtLaunch(setupCompleted: Bool) -> Bool {
        setupCompleted
    }

    nonisolated static func shouldInstallHooksAtLaunch(in defaults: UserDefaults = .standard) -> Bool {
        shouldInstallHooksAtLaunch(setupCompleted: defaults.bool(forKey: AppSettings.setupCompletedKey))
    }

    /// Any occurrence of the home folder in free text (an activity line) shown as "~".
    nonisolated static func abbreviatingHomeInText(_ text: String, home: String = NSHomeDirectory()) -> String {
        text.replacingOccurrences(of: home, with: "~")
    }

    nonisolated static func abbreviatingHome(
        _ url: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> String {
        let homePath = home.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        if path == homePath {
            return "~"
        }
        if path.hasPrefix(homePath + "/") {
            return "~" + path.dropFirst(homePath.count)
        }
        return path
    }

    nonisolated static func claudePreview(
        accountDirectory: URL,
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> HookPreview {
        let settingsURL = accountDirectory.appendingPathComponent("settings.json")
        let shimURL = accountDirectory.appendingPathComponent("hooks", isDirectory: true)
            .appendingPathComponent("lazynotch-hook.sh")
        let sharedURL = HookInstaller.sharedHookScriptURL(home: home)
        let data = HookInstaller.upsertHookSettings(from: nil, command: HookInstaller.hookCommand)
        let json = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return HookPreview(
            files: [
                abbreviatingHome(settingsURL, home: home),
                abbreviatingHome(shimURL, home: home),
                abbreviatingHome(sharedURL, home: home),
            ],
            fragment: json
        )
    }

    nonisolated static func codexPreview(
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> HookPreview {
        let codexDir = home.appendingPathComponent(".codex", isDirectory: true)
        let hooksJSONURL = codexDir.appendingPathComponent("hooks.json")
        let configURL = codexDir.appendingPathComponent("config.toml")
        let scriptURL = codexDir.appendingPathComponent("hooks", isDirectory: true)
            .appendingPathComponent("lazynotch-codex-hook.sh")
        let jsonData = CodexHookInstaller.upsertHooksJSON(from: nil, command: scriptURL.path)
        let json = jsonData.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        let toml = CodexHookInstaller.upsertFeatureFlag(in: nil).trimmingCharacters(in: .whitespacesAndNewlines)
        let fragment = """
        // ~/.codex/hooks.json
        \(json)

        # ~/.codex/config.toml
        \(toml)
        """
        return HookPreview(
            files: [
                abbreviatingHome(hooksJSONURL, home: home),
                abbreviatingHome(configURL, home: home),
                abbreviatingHome(scriptURL, home: home),
            ],
            fragment: fragment
        )
    }

    nonisolated static func devinPreview(
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> HookPreview {
        let devinDir = home.appendingPathComponent(".config", isDirectory: true)
            .appendingPathComponent("devin", isDirectory: true)
        let configURL = devinDir.appendingPathComponent("config.json")
        let scriptURL = devinDir.appendingPathComponent("hooks", isDirectory: true)
            .appendingPathComponent("lazynotch-devin-hook.sh")
        let data = DevinHookInstaller.upsertConfig(from: nil, command: scriptURL.path)
        let json = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return HookPreview(
            files: [
                abbreviatingHome(configURL, home: home),
                abbreviatingHome(scriptURL, home: home),
            ],
            fragment: json
        )
    }

    /// OpenCode's plugin is shown whole; the other two show the hooks they get.
    nonisolated static func cliPreview(
        _ provider: AgentProvider, home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> HookPreview? {
        guard let installer = CLIHookInstaller(provider, home: home) else { return nil }
        let data = if let script = installer.scriptURL {
            installer.config(adding: script.path, to: nil)
        } else {
            Bundle.main.url(forResource: CLIHookInstaller.pluginName, withExtension: "js").flatMap { try? Data(contentsOf: $0) }
        }
        return HookPreview(
            files: [installer.configURL, installer.scriptURL].compactMap { $0 }.map { abbreviatingHome($0, home: home) },
            fragment: data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        )
    }

    nonisolated static func cursorPreview(
        home: URL = FileManager.default.homeDirectoryForCurrentUser
    ) -> HookPreview {
        let cursorDir = home.appendingPathComponent(".cursor", isDirectory: true)
        let scriptURL = CursorHookInstaller.scriptURL(in: cursorDir)
        let data = CursorHookInstaller.upsertConfig(from: nil, scriptPath: scriptURL.path)
        let json = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        return HookPreview(
            files: [
                abbreviatingHome(CursorHookInstaller.configURL(in: cursorDir), home: home),
                abbreviatingHome(scriptURL, home: home),
            ],
            fragment: json
        )
    }
}
