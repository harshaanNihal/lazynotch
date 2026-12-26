import Foundation
import os.log

/// The `hooks` object of an agent config. Claude, Codex and Devin nest the commands:
/// `{"hooks": {"<event>": [{"matcher": …, "hooks": [{"type": "command", "command": …}]}]}}`.
/// Cursor's entries are flat: `{"version": 1, "hooks": {"<event>": [{"command": …}]}}`.
/// `isManaged` tells whether a hook command is lazynotch's.
nonisolated enum HookConfigJSON {
    /// The config to edit: empty for a missing or blank file, nil when it isn't a JSON object.
    static func editableObject(from existingData: Data?) -> [String: Any]? {
        guard let existingData, !HookFile.isBlank(existingData) else { return [:] }
        return try? JSONSerialization.jsonObject(with: existingData) as? [String: Any]
    }

    /// The `hooks` object of `json`: empty when absent, nil when it exists but isn't an object.
    static func hooksObject(in json: [String: Any]) -> [String: Any]? {
        guard let value = json["hooks"] else { return [:] }
        return value as? [String: Any]
    }

    /// The entries for `event`: empty when absent, nil when the value isn't an array of objects.
    static func entries(for event: String, in hooks: [String: Any]) -> [[String: Any]]? {
        guard let value = hooks[event] else { return [] }
        return value as? [[String: Any]]
    }

    /// True when `command` runs a script at a path whose last component is one of `names`, quoted or not.
    /// A bare word such as `grep lazynotch-hook.sh` or a longer file name such as `my-lazynotch-hook.sh` doesn't count.
    static func runsScript(_ command: String, namedAnyOf names: [String]) -> Bool {
        let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"';|&()=<>`"))
        return command.components(separatedBy: separators).contains { token in
            token.contains("/") && names.contains((token as NSString).lastPathComponent)
        }
    }

    static func serialize(_ json: [String: Any], options: JSONSerialization.WritingOptions) -> Data? {
        try? JSONSerialization.data(withJSONObject: json, options: options)
    }

    static func containsManagedHook(in data: Data?, isManaged: (String) -> Bool) -> Bool {
        guard let data,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let hooks = json["hooks"] as? [String: Any] else {
            return false
        }

        return hooks.values.contains { value in
            guard let entries = value as? [[String: Any]] else { return false }
            return entries.contains { commands(in: $0).contains(where: isManaged) }
        }
    }

    /// The commands an entry runs: its nested hooks', or its own when the entry is flat.
    static func commands(in entry: [String: Any]) -> [String] {
        guard let nested = entry["hooks"] as? [[String: Any]] else {
            return [entry["command"] as? String].compactMap { $0 }
        }
        return nested.compactMap { $0["command"] as? String }
    }

    // WHY: Prune only lazynotch's hook commands instead of dropping the whole
    // matcher entry, so an unrelated hook a user added to the same entry
    // survives toggling lazynotch off.
    static func pruneManagedHooks(from entries: [[String: Any]], isManaged: (String) -> Bool) -> [[String: Any]] {
        entries.compactMap { entry in
            guard let entryHooks = entry["hooks"] as? [[String: Any]] else {
                return commands(in: entry).contains(where: isManaged) ? nil : entry
            }

            let filteredHooks = entryHooks.filter { hook in
                !isManaged(hook["command"] as? String ?? "")
            }

            guard !filteredHooks.isEmpty else {
                return nil
            }

            var updatedEntry = entry
            updatedEntry["hooks"] = filteredHooks
            return updatedEntry
        }
    }

    /// Nil when the config isn't a JSON object with a `hooks` object.
    static func removeManagedHooks(
        from existingData: Data?,
        isManaged: (String) -> Bool,
        options: JSONSerialization.WritingOptions
    ) -> Data? {
        guard let existingData,
              var json = try? JSONSerialization.jsonObject(with: existingData) as? [String: Any],
              let hooks = json["hooks"] as? [String: Any] else {
            return nil
        }

        var updatedHooks: [String: Any] = [:]
        for (event, value) in hooks {
            guard let entries = value as? [[String: Any]] else {
                updatedHooks[event] = value
                continue
            }

            let prunedEntries = pruneManagedHooks(from: entries, isManaged: isManaged)
            if !prunedEntries.isEmpty {
                updatedHooks[event] = prunedEntries
            }
        }

        if updatedHooks.isEmpty {
            json.removeValue(forKey: "hooks")
        } else {
            json["hooks"] = updatedHooks
        }

        return serialize(json, options: options)
    }

    /// Uninstall: removes lazynotch's hooks from the config at `url`, leaving a file that isn't valid JSON as it is.
    static func pruneManagedHooks(
        inConfigAt url: URL,
        fileDescription: String,
        isManaged: (String) -> Bool,
        options: JSONSerialization.WritingOptions,
        logger: Logger
    ) {
        let existingData = try? Data(contentsOf: url)
        guard let data = removeManagedHooks(from: existingData, isManaged: isManaged, options: options) else {
            if let existingData, !HookFile.isBlank(existingData),
               (try? JSONSerialization.jsonObject(with: existingData)) == nil {
                logger.error("Skipped pruning \(fileDescription, privacy: .public) on uninstall: file is not valid JSON; stale hook references may remain")
            }
            return
        }

        do {
            try HookFile.writeConfig(data, to: url)
        } catch {
            logger.error("Failed to write \(fileDescription, privacy: .public) on uninstall: \(error.localizedDescription)")
        }
    }
}
