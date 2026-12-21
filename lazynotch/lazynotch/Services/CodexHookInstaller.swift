import Foundation
import os.log

nonisolated private let codexHookLogger = Logger(subsystem: "com.lazynotch.app", category: "CodexHookInstaller")

struct CodexHookInstaller {
    nonisolated private static let hookScriptName = "lazynotch-codex-hook.sh"
    nonisolated private static let hooksJSONWritingOptions: JSONSerialization.WritingOptions = [.prettyPrinted, .sortedKeys]

    nonisolated static var codexDirectoryURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex", isDirectory: true)
    }

    nonisolated static var hooksJSONURL: URL {
        codexDirectoryURL.appendingPathComponent("hooks.json")
    }

    nonisolated static var configURL: URL {
        codexDirectoryURL.appendingPathComponent("config.toml")
    }

    nonisolated static var hooksDirectoryURL: URL {
        codexDirectoryURL.appendingPathComponent("hooks", isDirectory: true)
    }

    nonisolated static var hookScriptURL: URL {
        hooksDirectoryURL.appendingPathComponent(hookScriptName)
    }

    nonisolated static var hookCommand: String {
        HookFile.shellWord(forPath: hookScriptURL.path)
    }

    @discardableResult
    nonisolated static func installIfNeeded() -> Bool {
        #if DEBUG
        if CaptureMode.isOn { return false }  // capture mode never touches ~/.claude*, ~/.codex or ~/.config
        #endif
        let fileManager = FileManager.default

        guard codexDirectoryExists(fileManager: fileManager, directoryURL: codexDirectoryURL) else {
            codexHookLogger.warning("Codex not installed (config dir not found at \(codexDirectoryURL.path, privacy: .public))")
            return false
        }

        guard HookFile.installBundledScript(
            named: "lazynotch-codex-hook",
            to: hookScriptURL,
            agentName: "Codex",
            logger: codexHookLogger
        ) else { return false }

        let hadFeatureFlag = isFeatureEnabled(in: try? String(contentsOf: configURL, encoding: .utf8))
        guard updateHookConfigs(hooksJSONAt: hooksJSONURL, configAt: configURL, command: hookCommand) else {
            return false
        }
        if !hadFeatureFlag, isFeatureEnabled(in: try? String(contentsOf: configURL, encoding: .utf8)) {
            AppSettings.setCodexAddedHooksFeatureFlag(true)
        }
        return true
    }

    nonisolated static func updateHookConfigs(hooksJSONAt hooksURL: URL, configAt configURL: URL, command: String) -> Bool {
        // Enabling hooks while hooks.json is unreadable would have Codex load the broken file.
        guard updateHooksJSON(at: hooksURL, command: command) else { return false }
        return updateConfig(at: configURL)
    }

    nonisolated static func uninstall() {
        if CaptureMode.isOn { return }  // capture mode never touches ~/.claude*, ~/.codex or ~/.config
        try? FileManager.default.removeItem(at: hookScriptURL)

        HookConfigJSON.pruneManagedHooks(
            inConfigAt: hooksJSONURL,
            fileDescription: "Codex hooks.json",
            isManaged: isManagedCommand,
            options: hooksJSONWritingOptions,
            logger: codexHookLogger
        )
    }

    nonisolated static func removeManagedHooksJSON(from existingData: Data?) -> Data? {
        HookConfigJSON.removeManagedHooks(from: existingData, isManaged: isManagedCommand, options: hooksJSONWritingOptions)
    }

    nonisolated static func upsertHooksJSON(from existingData: Data?, command: String) -> Data? {
        guard var json = HookConfigJSON.editableObject(from: existingData) else { return nil }

        guard var hooks = HookConfigJSON.hooksObject(in: json) else { return nil }

        let desiredHookEvents: [String: [[String: Any]]] = [
            "SessionStart": [makeHookGroup(matcher: "startup|resume", command: command)],
            "UserPromptSubmit": [makeHookGroup(matcher: nil, command: command)],
            "Stop": [makeHookGroup(matcher: nil, command: command, timeout: 30)],
        ]

        for event in desiredHookEvents.keys where HookConfigJSON.entries(for: event, in: hooks) == nil {
            return nil
        }

        for (event, desiredEntries) in desiredHookEvents {
            let existingEntries = HookConfigJSON.entries(for: event, in: hooks) ?? []
            hooks[event] = HookConfigJSON.pruneManagedHooks(from: existingEntries, isManaged: isManagedCommand) + desiredEntries
        }

        json["hooks"] = hooks

        return HookConfigJSON.serialize(json, options: hooksJSONWritingOptions)
    }

    nonisolated private static func isManagedCommand(_ command: String) -> Bool {
        HookConfigJSON.runsScript(command, namedAnyOf: [hookScriptName])
    }

    private nonisolated static let featureLine = "hooks = true"
    private nonisolated static let hooksKeyPattern = #"(?m)^[ \t]*hooks[ \t]*=[^\r\n]*"#
    private nonisolated static let legacyKeyPattern = #"(?m)^[ \t]*codex_hooks[ \t]*=[^\r\n]*"#
    private nonisolated static let legacyKeyLinePattern = #"(?m)^[ \t]*codex_hooks[ \t]*=[^\r\n]*\r?\n?"#
    private nonisolated static let featuresHeaderPattern = #"(?m)^\[features\][ \t]*(#[^\r\n]*)?\r?$"#
    private nonisolated static let enabledPattern = #"(?m)^[ \t]*hooks[ \t]*=[ \t]*true[ \t]*(#[^\r\n]*)?\r?$"#
    private nonisolated static let enabledLinePattern = #"(?m)^[ \t]*hooks[ \t]*=[ \t]*true[ \t]*(#[^\r\n]*)?(\r?\n|$)"#

    // `features` written as dotted keys or an inline table at the top of the file, not as a `[features]` table.
    private nonisolated static let dottedFeaturesPattern = #"(?m)^[ \t]*features[ \t]*\."#
    private nonisolated static let dottedHooksPattern = #"(?m)^[ \t]*features[ \t]*\.[ \t]*hooks[ \t]*=[^\r\n]*"#
    private nonisolated static let dottedEnabledPattern = #"(?m)^[ \t]*features[ \t]*\.[ \t]*hooks[ \t]*=[ \t]*true[ \t]*(#[^\r\n]*)?\r?$"#
    private nonisolated static let dottedEnabledLinePattern = #"(?m)^[ \t]*features[ \t]*\.[ \t]*hooks[ \t]*=[ \t]*true[ \t]*(#[^\r\n]*)?(\r?\n|$)"#
    private nonisolated static let inlineFeaturesPattern = #"(?m)^[ \t]*features[ \t]*="#
    private nonisolated static let tableHeaderPattern = #"(?m)^[ \t]*\["#

    private nonisolated static func rootRange(of text: String) -> Range<String.Index> {
        text.startIndex..<(text[...].range(of: tableHeaderPattern, options: .regularExpression)?.lowerBound ?? text.endIndex)
    }

    /// True when `features` is an inline table, which can't take another key without rewriting it.
    nonisolated static func hasInlineFeatures(in contents: String) -> Bool {
        guard featuresHeaderRange(in: contents) == nil else { return false }
        return contents[rootRange(of: contents)].range(of: inlineFeaturesPattern, options: .regularExpression) != nil
    }

    private nonisolated static func featuresHeaderRange(in text: String) -> Range<String.Index>? {
        text.range(of: featuresHeaderPattern, options: .regularExpression)
    }

    /// Sets `features.hooks = true` among the top-level dotted keys; nil when `features` isn't written that way.
    private nonisolated static func upsertDottedFeatureFlag(in text: String) -> String? {
        var text = text
        let root = rootRange(of: text)
        if let existing = text[root].range(of: dottedHooksPattern, options: .regularExpression) {
            text.replaceSubrange(existing, with: "features.\(featureLine)")
            return text
        }
        guard let dotted = text[root].range(of: dottedFeaturesPattern, options: .regularExpression) else { return nil }
        guard let newline = text[dotted.upperBound...].firstIndex(of: "\n") else {
            return text + "\nfeatures.\(featureLine)\n"
        }
        text.insert(contentsOf: "features.\(featureLine)\n", at: text.index(after: newline))
        return text
    }

    nonisolated static func upsertFeatureFlag(in existingContents: String?) -> String {
        var text = existingContents ?? ""

        if featuresHeaderRange(in: text) == nil {
            // A second `[features]` table would be a duplicate key and Codex would reject the whole file.
            if hasInlineFeatures(in: text) { return text }
            if let updated = upsertDottedFeatureFlag(in: text) { return updated }
        }

        guard let section = featuresSectionBodyRange(in: &text) else {
            if !text.isEmpty && !text.hasSuffix("\n") {
                text += "\n"
            }
            return text + "\n[features]\n\(featureLine)\n"
        }

        var body = String(text[section])
        if let range = body.range(of: hooksKeyPattern, options: .regularExpression) {
            body.replaceSubrange(range, with: featureLine)
            body = body.replacingOccurrences(of: legacyKeyLinePattern, with: "", options: .regularExpression)
        } else if let range = body.range(of: legacyKeyPattern, options: .regularExpression) {
            body.replaceSubrange(range, with: featureLine)
        } else {
            body = "\(featureLine)\n" + body
        }
        text.replaceSubrange(section, with: body)
        return text
    }

    nonisolated static func removeFeatureFlag(in existingContents: String) -> String {
        var text = existingContents
        if featuresHeaderRange(in: text) == nil {
            let root = rootRange(of: text)
            guard let line = text[root].range(of: dottedEnabledLinePattern, options: .regularExpression) else {
                return existingContents
            }
            text.removeSubrange(line)
            return text
        }
        guard text.range(of: featuresHeaderPattern, options: .regularExpression) != nil,
              let section = featuresSectionBodyRange(in: &text),
              let flagRange = text[section].range(of: enabledLinePattern, options: .regularExpression) else {
            return existingContents
        }

        text.removeSubrange(flagRange)

        // If lazyNotch's [features] section is now empty, drop the header too.
        if let updatedHeader = text.range(of: featuresHeaderPattern, options: .regularExpression),
           let updatedSection = featuresSectionBodyRange(in: &text),
           text[updatedSection].allSatisfy({ $0.isWhitespace }) {
            var removeStart = updatedHeader.lowerBound
            let removeEnd = updatedSection.upperBound
            if removeStart > text.startIndex {
                let before = text[..<removeStart]
                if before == "\r\n" || before == "\n" {
                    removeStart = text.startIndex
                } else if before.hasSuffix("\r\n\r\n") {
                    removeStart = text.index(removeStart, offsetBy: -2)
                } else if before.hasSuffix("\n\n") {
                    removeStart = text.index(removeStart, offsetBy: -1)
                }
            }
            text.removeSubrange(removeStart..<removeEnd)
        }
        return text
    }

    nonisolated static func hasAnyHooks(in hooksData: Data?) -> Bool {
        guard let hooksData,
              let json = try? JSONSerialization.jsonObject(with: hooksData) as? [String: Any],
              let hooks = json["hooks"] as? [String: Any] else {
            return false
        }
        return !hooks.isEmpty
    }

    nonisolated static func removeAddedFeatureFlagIfNeeded(
        defaults: UserDefaults = .standard,
        hooksJSONAt hooksURL: URL = hooksJSONURL,
        configAt configURL: URL = configURL
    ) {
        guard AppSettings.codexAddedHooksFeatureFlag(in: defaults) else { return }
        defer { AppSettings.setCodexAddedHooksFeatureFlag(false, in: defaults) }
        guard !hasAnyHooks(in: try? Data(contentsOf: hooksURL)),
              let existingContents = try? String(contentsOf: configURL, encoding: .utf8),
              isFeatureEnabled(in: existingContents) else {
            return
        }
        let updated = removeFeatureFlag(in: existingContents)
        guard updated != existingContents else { return }
        do {
            try HookFile.writeConfig(Data(updated.utf8), to: configURL)
        } catch {
            codexHookLogger.error("Failed to clean up Codex config.toml: \(error.localizedDescription)")
        }
    }

    private nonisolated static func featuresSectionBodyRange(in text: inout String) -> Range<String.Index>? {
        guard let header = text.range(of: featuresHeaderPattern, options: .regularExpression) else {
            return nil
        }
        guard let newlineIndex = text[header.upperBound...].utf8.firstIndex(of: UInt8(ascii: "\n")) else {
            text.insert("\n", at: header.upperBound)
            return featuresSectionBodyRange(in: &text)
        }
        let bodyStart = text.utf8.index(after: newlineIndex)
        let bodyEnd = text[bodyStart...].range(of: #"(?m)^[ \t]*\["#, options: .regularExpression)?.lowerBound
            ?? text.endIndex
        return bodyStart..<bodyEnd
    }

    nonisolated static func isHookInstalled(in hooksData: Data?) -> Bool {
        HookConfigJSON.containsManagedHook(in: hooksData, isManaged: isManagedCommand)
    }

    nonisolated static func isFeatureEnabled(in configContents: String?) -> Bool {
        guard var text = configContents else { return false }
        if featuresHeaderRange(in: text) == nil {
            return text[rootRange(of: text)].range(of: dottedEnabledPattern, options: .regularExpression) != nil
        }
        guard let section = featuresSectionBodyRange(in: &text) else { return false }
        return text[section].range(of: enabledPattern, options: .regularExpression) != nil
    }

    nonisolated static func isInstalled() -> Bool {
        let hooksData = try? Data(contentsOf: hooksJSONURL)
        let configContents = try? String(contentsOf: configURL, encoding: .utf8)
        return isHookInstalled(in: hooksData) && isFeatureEnabled(in: configContents)
    }

    nonisolated static func codexDirectoryExists(
        fileManager: FileManager = .default,
        directoryURL: URL = codexDirectoryURL
    ) -> Bool {
        fileManager.fileExists(atPath: directoryURL.path)
    }

    nonisolated private static func makeHookGroup(
        matcher: String?,
        command: String,
        timeout: Int? = nil
    ) -> [String: Any] {
        var hook: [String: Any] = [
            "type": "command",
            "command": command,
        ]
        if let timeout {
            hook["timeout"] = timeout
        }

        var group: [String: Any] = [
            "hooks": [hook]
        ]
        if let matcher, !matcher.isEmpty {
            group["matcher"] = matcher
        }

        return group
    }

    nonisolated static func updateHooksJSON(at url: URL, command: String) -> Bool {
        let existingData = try? Data(contentsOf: url)

        guard let data = upsertHooksJSON(from: existingData, command: command) else {
            codexHookLogger.error("Skipped updating Codex hooks.json: existing file is not valid JSON")
            return false
        }

        guard data != existingData else { return true }

        do {
            try HookFile.writeConfig(data, to: url, expecting: existingData)
            return true
        } catch {
            codexHookLogger.error("Failed to write Codex hooks.json: \(error.localizedDescription)")
            return false
        }
    }

    nonisolated static func updateConfig(at url: URL) -> Bool {
        let existingData = try? Data(contentsOf: url)
        let existingContents = try? String(contentsOf: url, encoding: .utf8)
        if let existingContents, hasInlineFeatures(in: existingContents) {
            codexHookLogger.error("Left Codex config.toml unchanged: `features` is an inline table; enable `hooks = true` in it by hand")
            return false
        }
        let updatedContents = upsertFeatureFlag(in: existingContents)

        guard updatedContents != existingContents else { return true }

        do {
            try HookFile.writeConfig(Data(updatedContents.utf8), to: url, expecting: existingData)
            return true
        } catch {
            codexHookLogger.error("Failed to write Codex config.toml: \(error.localizedDescription)")
            return false
        }
    }
}
