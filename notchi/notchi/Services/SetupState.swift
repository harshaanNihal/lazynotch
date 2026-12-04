import Foundation
import Observation

/// Tracks first-run onboarding state, launch hook-install gating, and pure hook config previews.
@MainActor
@Observable
final class SetupState {
    static let shared = SetupState()

    var isSetupShowing = false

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
            return !defaults.bool(forKey: AppSettings.setupCompletedKey)
        }

        let domain = bundleIdentifier.flatMap { defaults.persistentDomain(forName: $0) }
        let isNewInstall = domain == nil || domain?.isEmpty == true
        if isNewInstall {
            defaults.set(false, forKey: AppSettings.showDaySectionKey)
            defaults.set(false, forKey: AppSettings.showRewriteSectionKey)
            defaults.set(false, forKey: AppSettings.showDispatchSectionKey)
            defaults.set(false, forKey: AppSettings.setupCompletedKey)
            return true
        } else {
            defaults.set(true, forKey: AppSettings.setupCompletedKey)
            return false
        }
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
            .appendingPathComponent("notchi-hook.sh")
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
            .appendingPathComponent("notchi-codex-hook.sh")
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
            .appendingPathComponent("notchi-devin-hook.sh")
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
}
