import Foundation
import os.log

nonisolated private let cursorHookLogger = Logger(subsystem: "com.lazynotch.app", category: "CursorHookInstaller")

/// Cursor's user hooks: `~/.cursor/hooks.json` with flat entries, running lazyNotch's script.
struct CursorHookInstaller {
    nonisolated private static let hookScriptName = "lazynotch-cursor-hook.sh"
    // WHY: none of these waits for an allow or deny, so the hook can never block or approve anything.
    // beforeSubmitPrompt is the one that reads a reply.
    nonisolated static let supportedEvents = [
        "sessionStart",
        "sessionEnd",
        "beforeSubmitPrompt",
        "postToolUse",
        "postToolUseFailure",
        "subagentStop",
        "stop",
    ]
    nonisolated private static let configWritingOptions: JSONSerialization.WritingOptions =
        [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]

    nonisolated static var cursorDirectoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".cursor", isDirectory: true)
    }

    nonisolated static func configURL(in directoryURL: URL = cursorDirectoryURL) -> URL {
        directoryURL.appendingPathComponent("hooks.json")
    }

    nonisolated static func scriptURL(in directoryURL: URL = cursorDirectoryURL) -> URL {
        directoryURL.appendingPathComponent("hooks", isDirectory: true).appendingPathComponent(hookScriptName)
    }

    @discardableResult
    nonisolated static func installIfNeeded(in directoryURL: URL = cursorDirectoryURL) -> Bool {
        #if DEBUG
        if CaptureMode.isOn { return false }  // capture mode never touches agent configs
        #endif
        guard FileManager.default.fileExists(atPath: directoryURL.path) else {
            cursorHookLogger.warning("Cursor not installed (config dir not found at \(directoryURL.path, privacy: .public))")
            return false
        }

        let script = scriptURL(in: directoryURL)
        guard HookFile.installBundledScript(
            named: "lazynotch-cursor-hook",
            to: script,
            agentName: "Cursor",
            logger: cursorHookLogger
        ) else { return false }

        let config = configURL(in: directoryURL)
        let existingData = try? Data(contentsOf: config)
        guard let data = upsertConfig(from: existingData, scriptPath: script.path) else {
            cursorHookLogger.error("Left Cursor hooks.json untouched: it is not a JSON object lazyNotch can safely update")
            return false
        }

        return write(data, to: config, replacing: existingData)
    }

    nonisolated static func uninstall(in directoryURL: URL = cursorDirectoryURL) {
        if CaptureMode.isOn { return }
        let config = configURL(in: directoryURL)
        let existingData = try? Data(contentsOf: config)
        // Only a file that holds our hooks is rewritten, so a user's own hooks.json is never reformatted.
        if HookConfigJSON.containsManagedHook(in: existingData, isManaged: isManagedCommand) {
            guard let data = removeManagedHooks(from: existingData) else { return }
            if isLazyNotchsOwnFile(config, emptied: data) {
                // Read again: a file changed since it was read is left alone.
                guard (try? Data(contentsOf: config)) == existingData,
                      (try? FileManager.default.removeItem(at: config)) != nil else { return }
            } else {
                guard write(data, to: config, replacing: existingData) else { return }
            }
        }
        try? FileManager.default.removeItem(at: scriptURL(in: directoryURL))
    }

    nonisolated static func isInstalled(in directoryURL: URL = cursorDirectoryURL) -> Bool {
        isHookInstalled(in: try? Data(contentsOf: configURL(in: directoryURL)))
    }

    /// Anything of ours still there, even a partial install: what uninstall has to remove.
    nonisolated static func hasLeftovers(in directoryURL: URL = cursorDirectoryURL) -> Bool {
        FileManager.default.fileExists(atPath: scriptURL(in: directoryURL).path)
            || HookConfigJSON.containsManagedHook(
                in: try? Data(contentsOf: configURL(in: directoryURL)), isManaged: isManagedCommand
            )
    }

    /// True when lazyNotch made the file and nothing else is in it. A file the user already had was copied
    /// before its first write, and a link is the user's own arrangement.
    nonisolated private static func isLazyNotchsOwnFile(_ config: URL, emptied: Data) -> Bool {
        let empty: NSDictionary = ["version": 1, "hooks": [String: Any]()]
        return HookConfigJSON.editableObject(from: emptied).map { empty.isEqual(to: $0) } == true
            && (try? FileManager.default.destinationOfSymbolicLink(atPath: config.path)) == nil
            && !FileManager.default.fileExists(atPath: config.path + HookFile.backupSuffix)
    }

    /// The copy `HookFile` kept of the user's hooks.json. Nil while hooks.json is missing or unreadable, when
    /// that copy may be all the user has.
    nonisolated static func removableBackupURL(in directoryURL: URL = cursorDirectoryURL) -> URL? {
        let config = configURL(in: directoryURL)
        guard let data = try? Data(contentsOf: config),
              HookConfigJSON.editableObject(from: data) != nil else { return nil }
        let backup = URL(fileURLWithPath: config.resolvingSymlinksInPath().path + HookFile.backupSuffix)
        return FileManager.default.fileExists(atPath: backup.path) ? backup : nil
    }

    nonisolated static func upsertConfig(from existingData: Data?, scriptPath: String) -> Data? {
        guard var json = HookConfigJSON.editableObject(from: existingData),
              var hooks = HookConfigJSON.hooksObject(in: json) else { return nil }

        for event in supportedEvents {
            guard let entries = HookConfigJSON.entries(for: event, in: hooks) else { return nil }
            let command = "\(HookFile.shellWord(forPath: scriptPath)) \(event)"
            hooks[event] = HookConfigJSON.pruneManagedHooks(from: entries, isManaged: isManagedCommand)
                + [["command": command]]
        }

        if json["version"] == nil { json["version"] = 1 }
        json["hooks"] = hooks
        return HookConfigJSON.serialize(json, options: configWritingOptions)
    }

    nonisolated static func removeManagedHooks(from existingData: Data?) -> Data? {
        guard let data = HookConfigJSON.removeManagedHooks(
            from: existingData, isManaged: isManagedCommand, options: configWritingOptions
        ), var json = HookConfigJSON.editableObject(from: data) else { return nil }
        // Cursor's schema has a `hooks` object, so an emptied file keeps one.
        if json["hooks"] == nil { json["hooks"] = [String: Any]() }
        return HookConfigJSON.serialize(json, options: configWritingOptions)
    }

    nonisolated static func isHookInstalled(in configData: Data?) -> Bool {
        guard let configData,
              let json = try? JSONSerialization.jsonObject(with: configData) as? [String: Any],
              let hooks = json["hooks"] as? [String: Any] else {
            return false
        }

        return supportedEvents.allSatisfy { event in
            (HookConfigJSON.entries(for: event, in: hooks) ?? []).contains { entry in
                HookConfigJSON.commands(in: entry).contains(where: isManagedCommand)
            }
        }
    }

    nonisolated private static func write(_ data: Data, to url: URL, replacing original: Data?) -> Bool {
        guard data != original else { return true }
        do {
            // A file that already holds our entries is not the user's original: no copy of it is made.
            let isOriginal = !HookConfigJSON.containsManagedHook(in: original, isManaged: isManagedCommand)
            try HookFile.writeConfig(data, to: url, expecting: original, keepingBackup: isOriginal)
            return true
        } catch {
            cursorHookLogger.error("Failed to write Cursor hooks.json: \(error.localizedDescription)")
            return false
        }
    }

    nonisolated private static func isManagedCommand(_ command: String) -> Bool {
        HookConfigJSON.runsScript(command, namedAnyOf: [hookScriptName])
    }
}
