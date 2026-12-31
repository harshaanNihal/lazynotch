import Foundation
import os.log

nonisolated private let cliHookLogger = Logger(subsystem: "com.lazynotch.app", category: "CLIHookInstaller")

/// What lazyNotch writes for OpenCode, Gemini CLI and Copilot CLI, all inside the agent's own folder.
/// - OpenCode loads `plugins/lazynotch.js` by itself: one file, no config.
/// - Copilot CLI reads every file in `hooks/`, so its hooks sit in a file of lazyNotch's own.
/// - Gemini CLI keeps hooks in the user's `settings.json`, which is edited in place.
nonisolated struct CLIHookInstaller {
    let provider: AgentProvider
    let directoryURL: URL
    var fileManager: FileManager { .default }

    static let scriptName = "lazynotch-agent-hook.sh"
    static let pluginName = "lazynotch-opencode-plugin"
    private static let options: JSONSerialization.WritingOptions = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]

    init?(_ provider: AgentProvider, home: URL = FileManager.default.homeDirectoryForCurrentUser) {
        switch provider {
        case .opencode: directoryURL = home.appendingPathComponent(".config/opencode", isDirectory: true)
        case .gemini: directoryURL = home.appendingPathComponent(".gemini", isDirectory: true)
        case .copilot: directoryURL = home.appendingPathComponent(".copilot", isDirectory: true)
        case .claude, .codex, .devin, .cursor, .antigravity: return nil
        }
        self.provider = provider
    }

    /// The events each agent's hooks run on. OpenCode's plugin listens by itself.
    static func events(for provider: AgentProvider) -> [String] {
        switch provider {
        // PreCompress is left out: Gemini CLI runs it on every turn, also when nothing is compressed.
        case .gemini: ["SessionStart", "BeforeAgent", "BeforeTool", "AfterTool", "Notification", "AfterAgent", "SessionEnd"]
        // SessionStart is left out: Copilot CLI runs it beside the first prompt, and it can arrive second.
        case .copilot: ["UserPromptSubmit", "PreToolUse", "PermissionRequest", "PostToolUse", "Notification", "Stop", "SessionEnd"]
        default: []
        }
    }

    /// The file that holds or names the hooks.
    var configURL: URL {
        switch provider {
        case .opencode: directoryURL.appendingPathComponent("plugins/lazynotch.js")
        case .copilot: directoryURL.appendingPathComponent("hooks/lazynotch.json")
        default: directoryURL.appendingPathComponent("settings.json")
        }
    }

    /// Nil for OpenCode, whose plugin talks to lazyNotch itself.
    var scriptURL: URL? {
        provider == .opencode ? nil : directoryURL.appendingPathComponent("hooks/\(Self.scriptName)")
    }

    /// The copy `HookFile` kept of Gemini CLI's settings, the only file here that is the user's.
    var backupURL: URL? {
        guard provider == .gemini, let data = try? Data(contentsOf: configURL),
              HookConfigJSON.editableObject(from: data) != nil else { return nil }
        let backup = URL(fileURLWithPath: configURL.resolvingSymlinksInPath().path + HookFile.backupSuffix)
        return fileManager.fileExists(atPath: backup.path) ? backup : nil
    }

    var isAgentAvailable: Bool {
        // Antigravity keeps its files in ~/.gemini too, so the folder alone doesn't mean Gemini CLI.
        guard provider == .gemini else { return fileManager.fileExists(atPath: directoryURL.path) }
        return ["settings.json", "projects.json", "installation_id"].contains {
            fileManager.fileExists(atPath: directoryURL.appendingPathComponent($0).path)
        }
    }

    // MARK: Install and remove

    func install() -> Bool {
        if CaptureMode.isOn { return false }  // capture mode never touches agent configs
        guard isAgentAvailable else { return false }
        guard let scriptURL else {
            return HookFile.installBundledScript(
                named: Self.pluginName, withExtension: "js", to: configURL, agentName: provider.displayName, logger: cliHookLogger
            )
        }
        guard HookFile.installBundledScript(
            named: "lazynotch-agent-hook", to: scriptURL, agentName: provider.displayName, logger: cliHookLogger
        ) else { return false }
        let existing = try? Data(contentsOf: configURL)
        guard let data = config(adding: scriptURL.path, to: existing) else {
            cliHookLogger.error("Left \(configURL.path, privacy: .public) untouched: it is not a JSON object lazyNotch can safely update")
            return false
        }
        return write(data, replacing: existing)
    }

    func uninstall() {
        if CaptureMode.isOn { return }
        if provider == .gemini {
            let existing = try? Data(contentsOf: configURL)
            // Only a file that holds our hooks is rewritten, so the user's own settings are never reformatted.
            if HookConfigJSON.containsManagedHook(in: existing, isManaged: Self.isManaged) {
                guard let data = HookConfigJSON.removeManagedHooks(from: existing, isManaged: Self.isManaged, options: Self.options) else { return }
                if isLazyNotchsOwnFile(emptied: data) {
                    // Read again: a file changed since it was read is left alone.
                    guard (try? Data(contentsOf: configURL)) == existing, (try? fileManager.removeItem(at: configURL)) != nil else { return }
                } else {
                    guard write(data, replacing: existing) else { return }
                }
            }
        } else {
            try? fileManager.removeItem(at: configURL)
        }
        if let scriptURL { try? fileManager.removeItem(at: scriptURL) }
    }

    var isInstalled: Bool {
        guard let data = try? Data(contentsOf: configURL) else { return false }
        guard scriptURL != nil else { return true }
        guard let json = HookConfigJSON.editableObject(from: data), let hooks = HookConfigJSON.hooksObject(in: json) else { return false }
        return Self.events(for: provider).allSatisfy { event in
            (HookConfigJSON.entries(for: event, in: hooks) ?? []).contains { Self.commands(in: $0).contains(where: Self.isManaged) }
        }
    }

    /// Anything of ours still there, even a partial install: what uninstall has to remove.
    var hasLeftovers: Bool {
        if let scriptURL, fileManager.fileExists(atPath: scriptURL.path) { return true }
        if provider == .gemini {
            return HookConfigJSON.containsManagedHook(in: try? Data(contentsOf: configURL), isManaged: Self.isManaged)
        }
        return fileManager.fileExists(atPath: configURL.path)
    }

    /// True when lazyNotch made settings.json and nothing else is in it: the user's own was copied before its first write.
    private func isLazyNotchsOwnFile(emptied: Data) -> Bool {
        HookConfigJSON.editableObject(from: emptied)?.isEmpty == true
            && (try? fileManager.destinationOfSymbolicLink(atPath: configURL.path)) == nil
            && !fileManager.fileExists(atPath: configURL.path + HookFile.backupSuffix)
    }

    // MARK: Config

    /// `existing` with lazyNotch's hooks in it; nil when it can't be edited safely.
    func config(adding scriptPath: String, to existing: Data?) -> Data? {
        let word = HookFile.shellWord(forPath: scriptPath)
        let command = { (event: String) in "\(word) \(provider.rawValue) \(event)" }
        if provider == .copilot {
            // The whole file is ours, so it is written from scratch.
            let hooks = Dictionary(uniqueKeysWithValues: Self.events(for: provider).map { event in
                (event, [["type": "command", "bash": command(event), "timeoutSec": event == "PermissionRequest" ? 130 : 10] as [String: Any]])
            })
            return HookConfigJSON.serialize(["version": 1, "hooks": hooks], options: Self.options)
        }
        guard var json = HookConfigJSON.editableObject(from: existing), var hooks = HookConfigJSON.hooksObject(in: json) else { return nil }
        for event in Self.events(for: provider) {
            guard let entries = HookConfigJSON.entries(for: event, in: hooks) else { return nil }
            // Gemini CLI counts its timeout in milliseconds.
            let hook: [String: Any] = ["name": "lazynotch", "type": "command", "command": command(event), "timeout": 10_000]
            hooks[event] = HookConfigJSON.pruneManagedHooks(from: entries, isManaged: Self.isManaged) + [["hooks": [hook]]]
        }
        json["hooks"] = hooks
        return HookConfigJSON.serialize(json, options: Self.options)
    }

    private func write(_ data: Data, replacing original: Data?) -> Bool {
        guard data != original else { return true }
        do {
            // A file that already holds our entries is not the user's original: no copy of it is made.
            let isOriginal = provider == .gemini && !HookConfigJSON.containsManagedHook(in: original, isManaged: Self.isManaged)
            try HookFile.writeConfig(data, to: configURL, expecting: original, keepingBackup: isOriginal)
            return true
        } catch {
            cliHookLogger.error("Failed to write \(configURL.path, privacy: .public): \(error.localizedDescription)")
            return false
        }
    }

    /// Copilot CLI's key for the command is `bash`.
    private static func commands(in entry: [String: Any]) -> [String] {
        HookConfigJSON.commands(in: entry) + [entry["bash"] as? String].compactMap { $0 }
    }

    private static func isManaged(_ command: String) -> Bool {
        HookConfigJSON.runsScript(command, namedAnyOf: [scriptName])
    }
}
