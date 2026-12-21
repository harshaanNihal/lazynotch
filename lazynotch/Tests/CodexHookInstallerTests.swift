import Foundation
import XCTest
@testable import lazynotch

final class CodexHookInstallerTests: XCTestCase {
    private static let hookCommand = "/tmp/lazynotch-codex-hook.sh"
    // Truncated mid-object, like a hand edit saved halfway.
    private static let invalidHooksJSON = Data(#"{"hooks": {"Stop": ["#.utf8)

    private static func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    func testUpsertHooksJSONReturnsNilForInvalidExistingJSON() {
        XCTAssertNil(CodexHookInstaller.upsertHooksJSON(from: Self.invalidHooksJSON, command: Self.hookCommand))
    }

    func testUpsertHooksJSONTreatsAWhitespaceOnlyFileAsEmpty() {
        let whitespaceOnly = Data("\n  \n".utf8)

        let data = CodexHookInstaller.upsertHooksJSON(from: whitespaceOnly, command: Self.hookCommand)

        XCTAssertTrue(CodexHookInstaller.isHookInstalled(in: data))
    }

    func testUpdateHookConfigsLeavesConfigUntouchedWhenHooksJSONIsInvalid() throws {
        let directory = try Self.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let hooksURL = directory.appendingPathComponent("hooks.json")
        let configURL = directory.appendingPathComponent("config.toml")
        let originalConfig = Data("model = \"gpt-5\"\n".utf8)
        try Self.invalidHooksJSON.write(to: hooksURL)
        try originalConfig.write(to: configURL)

        XCTAssertFalse(CodexHookInstaller.updateHookConfigs(hooksJSONAt: hooksURL, configAt: configURL, command: Self.hookCommand))

        XCTAssertEqual(try Data(contentsOf: configURL), originalConfig)
    }

    func testUpdateHooksJSONLeavesAnInvalidFileUntouched() throws {
        let directory = try Self.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("hooks.json")
        try Self.invalidHooksJSON.write(to: url)

        _ = CodexHookInstaller.updateHooksJSON(at: url, command: Self.hookCommand)

        XCTAssertEqual(try Data(contentsOf: url), Self.invalidHooksJSON)
    }

    func testUpdateHooksJSONKeepsASymlinkedFileLinked() throws {
        let targetDirectory = try Self.makeTemporaryDirectory()
        let linkDirectory = try Self.makeTemporaryDirectory()
        defer {
            try? FileManager.default.removeItem(at: targetDirectory)
            try? FileManager.default.removeItem(at: linkDirectory)
        }
        let target = targetDirectory.appendingPathComponent("hooks.json")
        try Data("{}".utf8).write(to: target)
        let link = linkDirectory.appendingPathComponent("hooks.json")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)

        XCTAssertTrue(CodexHookInstaller.updateHooksJSON(at: link, command: Self.hookCommand))

        XCTAssertTrue(CodexHookInstaller.isHookInstalled(in: try Data(contentsOf: target)))
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: link.path), target.path)
    }

    func testUpdateHooksJSONWritesThroughASymlinkWhoseTargetDoesNotExistYet() throws {
        let targetDirectory = try Self.makeTemporaryDirectory()
        let linkDirectory = try Self.makeTemporaryDirectory()
        defer {
            try? FileManager.default.removeItem(at: targetDirectory)
            try? FileManager.default.removeItem(at: linkDirectory)
        }
        // A dotfiles checkout can link the config before the target file is first created.
        let target = targetDirectory.appendingPathComponent("hooks.json")
        let link = linkDirectory.appendingPathComponent("hooks.json")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)

        XCTAssertTrue(CodexHookInstaller.updateHooksJSON(at: link, command: Self.hookCommand))

        XCTAssertTrue(CodexHookInstaller.isHookInstalled(in: try Data(contentsOf: target)))
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: link.path), target.path)
    }

    func testUpdateHooksJSONFollowsAChainOfLinksToAMissingTarget() throws {
        let targetDirectory = try Self.makeTemporaryDirectory()
        let linkDirectory = try Self.makeTemporaryDirectory()
        defer {
            try? FileManager.default.removeItem(at: targetDirectory)
            try? FileManager.default.removeItem(at: linkDirectory)
        }
        let target = targetDirectory.appendingPathComponent("hooks.json")
        let sharedLink = targetDirectory.appendingPathComponent("shared.json")
        let link = linkDirectory.appendingPathComponent("hooks.json")
        try FileManager.default.createSymbolicLink(at: sharedLink, withDestinationURL: target)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: sharedLink)

        XCTAssertTrue(CodexHookInstaller.updateHooksJSON(at: link, command: Self.hookCommand))

        XCTAssertTrue(CodexHookInstaller.isHookInstalled(in: try Data(contentsOf: target)))
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: sharedLink.path), target.path)
    }

    func testUpdateConfigKeepsASymlinkedConfigLinked() throws {
        let targetDirectory = try Self.makeTemporaryDirectory()
        let linkDirectory = try Self.makeTemporaryDirectory()
        defer {
            try? FileManager.default.removeItem(at: targetDirectory)
            try? FileManager.default.removeItem(at: linkDirectory)
        }
        let target = targetDirectory.appendingPathComponent("config.toml")
        try Data("model = \"gpt-5\"\n".utf8).write(to: target)
        let link = linkDirectory.appendingPathComponent("config.toml")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)

        XCTAssertTrue(CodexHookInstaller.updateConfig(at: link))

        XCTAssertTrue(CodexHookInstaller.isFeatureEnabled(in: try String(contentsOf: target, encoding: .utf8)))
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: link.path), target.path)
    }

    func testCodexDirectoryExistsReturnsFalseWhenConfigDirectoryIsMissing() {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)

        XCTAssertFalse(CodexHookInstaller.codexDirectoryExists(directoryURL: tempRoot))
    }

    func testCodexDirectoryExistsReturnsTrueWhenConfigDirectoryExists() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        XCTAssertTrue(CodexHookInstaller.codexDirectoryExists(directoryURL: tempRoot))
    }

    func testUpsertHooksJSONAddsConfiguredHookCommand() throws {
        let data = CodexHookInstaller.upsertHooksJSON(from: nil, command: "/tmp/lazynotch-codex-hook.sh")

        XCTAssertTrue(CodexHookInstaller.isHookInstalled(in: data))

        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: XCTUnwrap(data)) as? [String: Any])
        let hooks = try XCTUnwrap(json["hooks"] as? [String: Any])
        XCTAssertNotNil(hooks["SessionStart"])
        XCTAssertNotNil(hooks["UserPromptSubmit"])
        XCTAssertNotNil(hooks["Stop"])
        XCTAssertNil(hooks["PreToolUse"])
        XCTAssertNil(hooks["PostToolUse"])
        let sessionStart = try XCTUnwrap(hooks["SessionStart"] as? [[String: Any]])
        let hookEntries = try XCTUnwrap(sessionStart.first?["hooks"] as? [[String: Any]])
        XCTAssertEqual(hookEntries.first?["command"] as? String, "/tmp/lazynotch-codex-hook.sh")
    }

    func testUpsertHooksJSONPreservesExistingEntriesAndAvoidsDuplicates() throws {
        let existing = try JSONSerialization.data(withJSONObject: [
            "hooks": [
                "Stop": [
                    [
                        "hooks": [
                            ["type": "command", "command": "/tmp/lazynotch-codex-hook.sh"],
                        ],
                    ],
                    [
                        "hooks": [
                            ["type": "command", "command": "echo other"],
                        ],
                    ],
                ],
            ],
        ])

        let updated = try XCTUnwrap(CodexHookInstaller.upsertHooksJSON(from: existing, command: "/tmp/lazynotch-codex-hook.sh"))
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: updated) as? [String: Any])
        let hooks = try XCTUnwrap(json["hooks"] as? [String: Any])
        let stopHooks = try XCTUnwrap(hooks["Stop"] as? [[String: Any]])

        XCTAssertEqual(stopHooks.count, 2)
        XCTAssertTrue(CodexHookInstaller.isHookInstalled(in: updated))
    }

    func testUpsertFeatureFlagEnablesCodexHooksInExistingFeaturesSection() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: """
        model = "gpt-5.4"

        [features]
        some_other_flag = true
        """)

        XCTAssertTrue(CodexHookInstaller.isFeatureEnabled(in: updated))
        XCTAssertTrue(updated.contains("some_other_flag = true"))
    }

    func testUpsertFeatureFlagAppendsFeaturesSectionWhenMissing() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: """
        model = "gpt-5.4"
        """)

        XCTAssertTrue(updated.contains("[features]"))
        XCTAssertTrue(updated.contains("hooks = true"))
        XCTAssertFalse(updated.contains("codex_hooks"))
    }

    func testUpsertFeatureFlagMigratesLegacyCodexHooksKeyInPlace() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: """
        model = "gpt-5.4"

        [features]
        codex_hooks = true
        js_repl = false
        """)

        XCTAssertEqual(updated, """
        model = "gpt-5.4"

        [features]
        hooks = true
        js_repl = false
        """)
    }

    func testUpsertFeatureFlagDropsLegacyKeyWhenNewKeyAlreadyPresent() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: """
        [features]
        hooks = false
        codex_hooks = true
        """)

        XCTAssertEqual(updated, """
        [features]
        hooks = true

        """)
    }

    func testUpsertFeatureFlagLeavesTopLevelInlineHooksTableAlone() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: """
        hooks = { state = { "/Users/me/.codex/hooks.json:stop:0:0" = { disabled = true } } }

        [features]
        codex_hooks = true
        """)

        XCTAssertEqual(updated, """
        hooks = { state = { "/Users/me/.codex/hooks.json:stop:0:0" = { disabled = true } } }

        [features]
        hooks = true
        """)
    }

    func testUpsertFeatureFlagDoesNotTouchHooksKeysInOtherSections() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: """
        [features]
        js_repl = false

        [plugins.demo]
        hooks = false
        """)

        XCTAssertEqual(updated, """
        [features]
        hooks = true
        js_repl = false

        [plugins.demo]
        hooks = false
        """)
    }

    func testUpsertFeatureFlagHandlesFeaturesHeaderAtEndOfFile() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: "model = \"gpt-5.4\"\n[features]")

        XCTAssertEqual(updated, "model = \"gpt-5.4\"\n[features]\nhooks = true\n")
    }

    func testIsFeatureEnabledOnlyConsidersFeaturesSection() {
        XCTAssertFalse(CodexHookInstaller.isFeatureEnabled(in: "hooks = true\n\n[features]\njs_repl = false\n"))
        XCTAssertTrue(CodexHookInstaller.isFeatureEnabled(in: "[features]\nhooks = true\n\n[plugins.demo]\nhooks = false\n"))
        XCTAssertFalse(CodexHookInstaller.isFeatureEnabled(in: "[plugins.demo]\nhooks = true\n"))
    }

    func testUpsertFeatureFlagMigratesCRLFConfigWithoutDuplicatingFeaturesTable() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: "model = \"gpt-5.4\"\r\n\r\n[features]\r\ncodex_hooks = true\r\njs_repl = false\r\n")

        XCTAssertEqual(updated, "model = \"gpt-5.4\"\r\n\r\n[features]\r\nhooks = true\r\njs_repl = false\r\n")
        XCTAssertEqual(updated.components(separatedBy: "[features]").count - 1, 1)
        XCTAssertTrue(CodexHookInstaller.isFeatureEnabled(in: updated))
    }

    func testUpsertFeatureFlagRecognisesFeaturesHeaderWithTrailingComment() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: """
        [features] # managed by lazynotch
        js_repl = false
        """)

        XCTAssertEqual(updated, """
        [features] # managed by lazynotch
        hooks = true
        js_repl = false
        """)
        XCTAssertTrue(CodexHookInstaller.isFeatureEnabled(in: updated))
    }

    func testIsFeatureEnabledAcceptsTrailingCommentAndCRLF() {
        XCTAssertTrue(CodexHookInstaller.isFeatureEnabled(in: "[features]\nhooks = true # keep\n"))
        XCTAssertTrue(CodexHookInstaller.isFeatureEnabled(in: "[features]\r\nhooks = true\r\n"))
        XCTAssertFalse(CodexHookInstaller.isFeatureEnabled(in: "[features]\nhooks = truely\n"))
    }

    func testIsFeatureEnabledIgnoresLegacyKey() {
        XCTAssertFalse(CodexHookInstaller.isFeatureEnabled(in: "[features]\ncodex_hooks = true\n"))
        XCTAssertTrue(CodexHookInstaller.isFeatureEnabled(in: "[features]\nhooks = true\n"))
        XCTAssertFalse(CodexHookInstaller.isFeatureEnabled(in: "[features]\nhooks = false\n"))
    }

    func testUpsertHooksJSONIsIdempotentSoReinstallSkipsRewrite() throws {
        let command = "/tmp/lazynotch-codex-hook.sh"
        let first = try XCTUnwrap(CodexHookInstaller.upsertHooksJSON(from: nil, command: command))
        let second = try XCTUnwrap(CodexHookInstaller.upsertHooksJSON(from: first, command: command))

        XCTAssertEqual(first, second)
    }

    func testUpsertFeatureFlagIsIdempotentSoReinstallSkipsRewrite() {
        let first = CodexHookInstaller.upsertFeatureFlag(in: nil)
        let second = CodexHookInstaller.upsertFeatureFlag(in: first)

        XCTAssertEqual(first, second)
    }

    func testRemoveManagedHooksJSONKeepsSiblingHookInSameEntry() throws {
        let existing = try JSONSerialization.data(withJSONObject: [
            "hooks": [
                "SessionStart": [
                    [
                        "hooks": [
                            ["type": "command", "command": "/tmp/lazynotch-codex-hook.sh"],
                            ["type": "command", "command": "echo other"],
                        ],
                    ],
                ],
            ],
        ])

        let updated = try XCTUnwrap(CodexHookInstaller.removeManagedHooksJSON(from: existing))
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: updated) as? [String: Any])
        let hooks = try XCTUnwrap(json["hooks"] as? [String: Any])
        let sessionStart = try XCTUnwrap(hooks["SessionStart"] as? [[String: Any]])
        let entryHooks = try XCTUnwrap(sessionStart.first?["hooks"] as? [[String: Any]])

        XCTAssertEqual(sessionStart.count, 1)
        XCTAssertEqual(entryHooks.count, 1)
        XCTAssertEqual(entryHooks.first?["command"] as? String, "echo other")
        XCTAssertFalse(CodexHookInstaller.isHookInstalled(in: updated))
    }

    func testRemoveManagedHooksJSONDropsHooksKeyWhenOnlyLazyNotchHooksExist() throws {
        let existing = try XCTUnwrap(CodexHookInstaller.upsertHooksJSON(from: nil, command: "/tmp/lazynotch-codex-hook.sh"))

        let updated = try XCTUnwrap(CodexHookInstaller.removeManagedHooksJSON(from: existing))
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: updated) as? [String: Any])

        XCTAssertNil(json["hooks"])
        XCTAssertFalse(CodexHookInstaller.isHookInstalled(in: updated))
    }

    func testRemoveManagedHooksJSONReturnsNilWhenNoHooksPresent() throws {
        let existing = try JSONSerialization.data(withJSONObject: ["someOtherKey": "value"])

        XCTAssertNil(CodexHookInstaller.removeManagedHooksJSON(from: existing))
    }

    func testUpsertHooksJSONLeavesUncastableHooksValuesAlone() {
        for original in [#"{"hooks": []}"#, #"{"hooks": {"Stop": [{"hooks": []}, "x"]}}"#] {
            XCTAssertNil(CodexHookInstaller.upsertHooksJSON(from: Data(original.utf8), command: Self.hookCommand), original)
        }
    }

    func testUpsertHooksJSONKeepsAUserHookWhoseFileNameContainsTheScriptName() throws {
        let userHook = "/usr/local/bin/my-lazynotch-codex-hook.sh"
        let existing = try JSONSerialization.data(withJSONObject: [
            "hooks": ["Stop": [["hooks": [["type": "command", "command": userHook]]]]],
        ])

        let updated = try XCTUnwrap(CodexHookInstaller.upsertHooksJSON(from: existing, command: Self.hookCommand))
        let removed = try XCTUnwrap(CodexHookInstaller.removeManagedHooksJSON(from: updated))

        XCTAssertEqual(try Self.commands(in: removed, event: "Stop"), [userHook])
        XCTAssertFalse(CodexHookInstaller.isHookInstalled(in: removed))
    }

    func testUpsertHooksJSONUpgradesAnOldUnquotedCommandWithoutDuplicates() throws {
        let oldCommand = "/Users/Mary Ann/.codex/hooks/lazynotch-codex-hook.sh"
        let newCommand = HookFile.shellQuote(oldCommand)
        let first = try XCTUnwrap(CodexHookInstaller.upsertHooksJSON(from: nil, command: oldCommand))

        let upgraded = try XCTUnwrap(CodexHookInstaller.upsertHooksJSON(from: first, command: newCommand))

        for event in ["SessionStart", "UserPromptSubmit", "Stop"] {
            XCTAssertEqual(try Self.commands(in: upgraded, event: event), [newCommand])
        }
    }

    func testPlainPathKeepsTheBareCommandAndReinstallRewritesNothing() throws {
        let plain = "/Users/mary/.codex/hooks/lazynotch-codex-hook.sh"
        XCTAssertEqual(HookFile.shellWord(forPath: plain), plain)
        let first = try XCTUnwrap(CodexHookInstaller.upsertHooksJSON(from: nil, command: plain))

        let second = try XCTUnwrap(CodexHookInstaller.upsertHooksJSON(from: first, command: HookFile.shellWord(forPath: plain)))

        XCTAssertEqual(second, first)
        XCTAssertEqual(try Self.commands(in: second, event: "Stop"), [plain])
    }

    func testPathWithSpecialCharactersIsQuoted() {
        XCTAssertEqual(HookFile.shellWord(forPath: "/Users/Mary Ann/x.sh"), "'/Users/Mary Ann/x.sh'")
        XCTAssertEqual(HookFile.shellWord(forPath: "/Users/o'neil/x.sh"), HookFile.shellQuote("/Users/o'neil/x.sh"))
    }

    func testUpsertFeatureFlagAddsToDottedFeatureKeysInsteadOfASecondTable() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: "model = \"x\"\nfeatures.other = true\n\n[profiles.a]\nfoo = 1\n")

        XCTAssertEqual(updated, "model = \"x\"\nfeatures.other = true\nfeatures.hooks = true\n\n[profiles.a]\nfoo = 1\n")
        XCTAssertFalse(updated.contains("[features]"))
        XCTAssertTrue(CodexHookInstaller.isFeatureEnabled(in: updated))
        XCTAssertEqual(CodexHookInstaller.upsertFeatureFlag(in: updated), updated)
    }

    func testUpsertFeatureFlagFlipsADottedHooksKeyAndCanRemoveIt() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: "features.hooks = false\nmodel = \"x\"\n")

        XCTAssertEqual(updated, "features.hooks = true\nmodel = \"x\"\n")
        XCTAssertEqual(CodexHookInstaller.removeFeatureFlag(in: updated), "model = \"x\"\n")
    }

    func testUpsertFeatureFlagLeavesAnInlineFeaturesTableAlone() throws {
        let original = "features = { other = true }\n"
        XCTAssertEqual(CodexHookInstaller.upsertFeatureFlag(in: original), original)

        let directory = try Self.makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let configURL = directory.appendingPathComponent("config.toml")
        try original.write(to: configURL, atomically: true, encoding: .utf8)

        XCTAssertFalse(CodexHookInstaller.updateConfig(at: configURL))
        XCTAssertEqual(try String(contentsOf: configURL, encoding: .utf8), original)
    }

    func testUpsertFeatureFlagIgnoresDottedFeaturesKeysInsideOtherTables() {
        let updated = CodexHookInstaller.upsertFeatureFlag(in: "[profiles.a]\nfeatures.x = 1\n")

        XCTAssertTrue(updated.hasSuffix("[features]\nhooks = true\n"))
    }

    private static func commands(in data: Data, event: String) throws -> [String] {
        let hooks = try XCTUnwrap((try JSONSerialization.jsonObject(with: data) as? [String: Any])?["hooks"] as? [String: Any])
        let entries = try XCTUnwrap(hooks[event] as? [[String: Any]])
        return entries.flatMap { ($0["hooks"] as? [[String: Any]] ?? []).compactMap { $0["command"] as? String } }
    }
}
