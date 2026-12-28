import Foundation
import XCTest
@testable import lazynotch

/// Cursor's flat hooks.json, the opt-in and the events. Every file here lives in a temporary folder.
@MainActor
final class CursorHookInstallerTests: XCTestCase {
    private static let scriptPath = "/tmp/cursor/hooks/lazynotch-cursor-hook.sh"
    private static let foreignEvents = [
        "sessionStart", "beforeSubmitPrompt", "preToolUse", "postToolUse", "beforeShellExecution",
        "beforeReadFile", "afterFileEdit", "subagentStop", "stop",
    ]

    private var cursorDirectory: URL!
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUpWithError() throws {
        try super.setUpWithError()
        cursorDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("lazynotch-cursor-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: cursorDirectory, withIntermediateDirectories: true)
        suiteName = "com.lazynotch.app.tests.cursor.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDownWithError() throws {
        defaults.removePersistentDomain(forName: suiteName)
        try? FileManager.default.removeItem(at: cursorDirectory)
        try super.tearDownWithError()
    }

    // MARK: Opt-in

    func testLaunchWritesNothingUntilCursorIsSwitchedOn() throws {
        nonisolated(unsafe) let store = try XCTUnwrap(defaults)
        let coordinator = IntegrationCoordinator(
            adapters: [CursorIntegration(directoryURL: cursorDirectory)],
            hooksEnabledPreference: { AppSettings.areHooksEnabled(for: $0, in: store) },
            setHooksEnabledPreference: { AppSettings.setHooksEnabled($0, for: $1, in: store) }
        )

        coordinator.installHooksIfNeeded()

        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: cursorDirectory.path), [])
        XCTAssertEqual(coordinator.installStatus(for: .cursor), .disabled)

        XCTAssertEqual(coordinator.setHooksEnabled(true, for: .cursor), .installed)
        XCTAssertTrue(AppSettings.areHooksEnabled(for: .cursor, in: store))

        XCTAssertEqual(coordinator.setHooksEnabled(false, for: .cursor), .disabled)
        XCTAssertFalse(AppSettings.areHooksEnabled(for: .cursor, in: store))
        XCTAssertFalse(CursorHookInstaller.hasLeftovers(in: cursorDirectory))
    }

    func testSetupToggleStartsOffAndFollowsTheConnectionOnARerun() {
        XCTAssertFalse(SetupView.initialToggle(for: .cursor, isRerun: false, defaults: defaults))
        XCTAssertFalse(SetupView.initialToggle(for: .cursor, isRerun: true, defaults: defaults))
        XCTAssertTrue(SetupView.initialToggle(for: .devin, isRerun: false, defaults: defaults))

        AppSettings.setHooksEnabled(true, for: .cursor, in: defaults)

        XCTAssertTrue(SetupView.initialToggle(for: .cursor, isRerun: true, defaults: defaults))
    }

    func testAHerdrCursorPaneIsNotHiddenAsHooked() {
        XCTAssertFalse(HerdrService.hookedKinds.contains("cursor"))
        XCTAssertTrue(HerdrService.hookedKinds.contains("devin"))
    }

    // MARK: hooks.json

    func testANewFileHasTheVersionAndOneFlatEntryPerEvent() throws {
        let json = try Self.object(CursorHookInstaller.upsertConfig(from: nil, scriptPath: Self.scriptPath))

        XCTAssertEqual(json["version"] as? Int, 1)
        let hooks = try XCTUnwrap(json["hooks"] as? [String: [[String: String]]])
        XCTAssertEqual(Set(hooks.keys), [
            "sessionStart", "sessionEnd", "beforeSubmitPrompt", "postToolUse", "postToolUseFailure", "subagentStop", "stop",
        ])
        for (event, entries) in hooks {
            XCTAssertEqual(entries, [["command": "\(Self.scriptPath) \(event)"]], event)
        }
    }

    func testConnectKeepsForeignHooksAndDisconnectRestoresTheFile() throws {
        let original = try Self.foreignConfig()

        let once = try XCTUnwrap(CursorHookInstaller.upsertConfig(from: original, scriptPath: Self.scriptPath))
        let twice = try XCTUnwrap(CursorHookInstaller.upsertConfig(from: once, scriptPath: Self.scriptPath))

        XCTAssertEqual(twice, once)
        XCTAssertTrue(CursorHookInstaller.isHookInstalled(in: once))
        let hooks = try XCTUnwrap(try Self.object(twice)["hooks"] as? [String: [[String: Any]]])
        let originalHooks = try XCTUnwrap(try Self.object(original)["hooks"] as? [String: [[String: Any]]])
        for (event, entries) in originalHooks {
            let kept = (hooks[event] ?? []).filter { !($0["command"] as? String ?? "").hasPrefix(Self.scriptPath) }
            XCTAssertEqual(kept as NSArray, entries as NSArray, event)
        }

        let removed = CursorHookInstaller.removeManagedHooks(from: twice)

        XCTAssertEqual(try Self.object(removed) as NSDictionary, try Self.object(original) as NSDictionary)
    }

    func testAnExistingVersionIsKept() throws {
        let existing = Data(#"{"version": 2, "hooks": {}}"#.utf8)

        let updated = CursorHookInstaller.upsertConfig(from: existing, scriptPath: Self.scriptPath)

        XCTAssertEqual(try Self.object(updated)["version"] as? Int, 2)
    }

    func testAnEmptiedFileKeepsAHooksObject() throws {
        let installed = CursorHookInstaller.upsertConfig(from: nil, scriptPath: Self.scriptPath)

        let json = try Self.object(CursorHookInstaller.removeManagedHooks(from: installed))

        XCTAssertEqual(json as NSDictionary, ["version": 1, "hooks": [String: Any]()] as NSDictionary)
    }

    func testAFileLazyNotchCannotSafelyEditIsRefused() {
        for unusable in [#"{ "version": 1, // comment"#, #"{"hooks": []}"#, #"{"hooks": {"stop": "x"}}"#] {
            XCTAssertNil(CursorHookInstaller.upsertConfig(from: Data(unusable.utf8), scriptPath: Self.scriptPath), unusable)
        }
    }

    func testAScriptPathWithSpacesIsStillRecognised() throws {
        let path = "/Users/Jo Doe/.cursor/hooks/lazynotch-cursor-hook.sh"

        let installed = CursorHookInstaller.upsertConfig(from: nil, scriptPath: path)

        XCTAssertTrue(CursorHookInstaller.isHookInstalled(in: installed))
        XCTAssertEqual(CursorHookInstaller.upsertConfig(from: installed, scriptPath: path), installed)
    }

    func testDisconnectLeavesAFileWithoutOurHooksByteForByte() throws {
        let original = Data(#"{"version":1,"hooks":{"stop":[{"command":"/usr/local/bin/audit.sh"}]}}"#.utf8)
        let config = CursorHookInstaller.configURL(in: cursorDirectory)
        try original.write(to: config)

        CursorHookInstaller.uninstall(in: cursorDirectory)

        XCTAssertEqual(try Data(contentsOf: config), original)
    }

    func testInstallThenUninstallInATemporaryFolder() throws {
        let original = try Self.foreignConfig()
        let config = CursorHookInstaller.configURL(in: cursorDirectory)
        try original.write(to: config)

        XCTAssertTrue(CursorHookInstaller.installIfNeeded(in: cursorDirectory))
        XCTAssertTrue(CursorHookInstaller.installIfNeeded(in: cursorDirectory))
        XCTAssertTrue(CursorHookInstaller.isInstalled(in: cursorDirectory))
        XCTAssertTrue(HookFile.hasExecutablePermissions(at: CursorHookInstaller.scriptURL(in: cursorDirectory)))
        let backup = try XCTUnwrap(CursorHookInstaller.removableBackupURL(in: cursorDirectory))
        XCTAssertEqual(backup.lastPathComponent, "hooks.json.lazynotch-bak")
        XCTAssertEqual(try Data(contentsOf: backup), original)

        CursorHookInstaller.uninstall(in: cursorDirectory)

        XCTAssertFalse(CursorHookInstaller.hasLeftovers(in: cursorDirectory))
        XCTAssertEqual(try Self.object(Data(contentsOf: config)) as NSDictionary, try Self.object(original) as NSDictionary)

        try Data("{ broken".utf8).write(to: config)
        XCTAssertNil(CursorHookInstaller.removableBackupURL(in: cursorDirectory), "the copy may be all the user has left")
    }

    func testDisconnectRemovesAFileLazyNotchMadeAndBacksUpNothing() throws {
        let config = CursorHookInstaller.configURL(in: cursorDirectory)
        XCTAssertTrue(CursorHookInstaller.installIfNeeded(in: cursorDirectory))

        CursorHookInstaller.uninstall(in: cursorDirectory)

        XCTAssertFalse(FileManager.default.fileExists(atPath: config.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: config.path + HookFile.backupSuffix))
    }

    func testAFileLazyNotchMadeIsKeptOnceItHoldsSomethingElse() throws {
        let config = CursorHookInstaller.configURL(in: cursorDirectory)
        XCTAssertTrue(CursorHookInstaller.installIfNeeded(in: cursorDirectory))
        var json = try Self.object(Data(contentsOf: config))
        json["note"] = "mine"
        try JSONSerialization.data(withJSONObject: json).write(to: config)

        CursorHookInstaller.uninstall(in: cursorDirectory)

        XCTAssertEqual(try Self.object(Data(contentsOf: config))["note"] as? String, "mine")
        XCTAssertFalse(FileManager.default.fileExists(atPath: config.path + HookFile.backupSuffix), "no copy of our own entries")
    }

    func testAnEmptyFileTheUserHadIsKept() throws {
        let config = CursorHookInstaller.configURL(in: cursorDirectory)
        try Data(#"{"version":1,"hooks":{}}"#.utf8).write(to: config)
        XCTAssertTrue(CursorHookInstaller.installIfNeeded(in: cursorDirectory))

        CursorHookInstaller.uninstall(in: cursorDirectory)

        XCTAssertTrue(FileManager.default.fileExists(atPath: config.path))
    }

    func testTheBackupIsNotRemovableWhileHooksJSONIsMissing() throws {
        let config = CursorHookInstaller.configURL(in: cursorDirectory)
        try Data("{}".utf8).write(to: URL(fileURLWithPath: config.path + HookFile.backupSuffix))

        XCTAssertNil(CursorHookInstaller.removableBackupURL(in: cursorDirectory), "it may be all the user has")
    }

    // MARK: Events

    func testEventsBecomeWhatTheNotchShows() throws {
        let integration = CursorIntegration(directoryURL: cursorDirectory)
        func observe(_ event: String, tool: String? = nil) -> AgentObservation? {
            integration.normalize(AgentHookEnvelope(provider: .cursor, sessionId: "c", cwd: "/tmp/p", event: event, tool: tool))
        }

        guard case .toolFinished(let call, true)? = observe("postToolUse", tool: "Shell")?.kind else {
            return XCTFail("expected a finished tool")
        }
        XCTAssertEqual(call.name, "Bash")
        guard case .toolFinished(_, true)? = observe("postToolUseFailure")?.kind else { return XCTFail("tool failure ends the tool") }
        guard case .turnEnded(_, _, false)? = observe("stop")?.kind else { return XCTFail("expected a clean finish") }
        guard case .turnEnded(_, _, true)? = observe("stopFailure")?.kind else { return XCTFail("expected a failed finish") }
        guard case .helperStopped? = observe("subagentStop")?.kind else { return XCTFail("expected a finished helper") }
        guard case .promptSubmitted? = observe("beforeSubmitPrompt")?.kind else { return XCTFail("expected a prompt") }
        guard case .sessionStarted? = observe("sessionStart")?.kind else { return XCTFail("expected a start") }
        guard case .ended? = observe("sessionEnd")?.kind else { return XCTFail("expected an end") }
        XCTAssertNil(observe("preToolUse"))
    }

    // MARK: Helpers

    private static func foreignConfig() throws -> Data {
        var hooks: [String: Any] = [:]
        for event in foreignEvents {
            hooks[event] = [
                ["command": "./hooks/audit.sh \(event)", "timeout": 30],
                ["command": "/opt/wrap-lazynotch-cursor-hook.sh", "matcher": "Shell"],
                ["type": "prompt", "prompt": "Is this safe?"],
            ]
        }
        return try JSONSerialization.data(withJSONObject: ["version": 1, "note": "mine", "hooks": hooks])
    }

    private static func object(_ data: Data?) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(data)) as? [String: Any])
    }
}
