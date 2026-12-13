import AppKit
import Carbon.HIToolbox
import XCTest
@testable import notchi

@MainActor
final class GlobalShortcutServiceTests: XCTestCase {
    func testDefaultTogglePanelShortcutUsesCommandOptionN() {
        XCTAssertEqual(GlobalShortcut.defaultTogglePanel.keyCode, UInt32(kVK_ANSI_N))
        XCTAssertEqual(GlobalShortcut.defaultTogglePanel.modifiers, UInt32(cmdKey | optionKey))
        XCTAssertEqual(GlobalShortcut.defaultTogglePanel.displayName, "⌥⌘N")
    }

    func testShortcutRawValueRoundTrips() throws {
        let shortcut = GlobalShortcut(keyCode: UInt32(kVK_ANSI_Period), modifiers: UInt32(cmdKey | shiftKey))
        let decoded = try XCTUnwrap(GlobalShortcut(rawValue: shortcut.rawValue))

        XCTAssertEqual(decoded, shortcut)
        XCTAssertEqual(decoded.displayName, "⇧⌘.")
    }

    func testSpecialKeysShowTheirMacOSGlyphs() {
        let expectedNames: [(keyCode: Int, name: String)] = [
            (kVK_Return, "⌥⌘↩"), (kVK_Tab, "⌥⌘⇥"), (kVK_Delete, "⌥⌘⌫"), (kVK_Escape, "⌥⌘⎋"),
        ]

        for (keyCode, name) in expectedNames {
            let shortcut = GlobalShortcut(keyCode: UInt32(keyCode), modifiers: UInt32(cmdKey | optionKey))

            XCTAssertEqual(shortcut.displayName, name)
        }
    }

    func testShortcutTranscribesKeyEventWithPrimaryModifier() throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command, .option],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "p",
            charactersIgnoringModifiers: "p",
            isARepeat: false,
            keyCode: UInt16(kVK_ANSI_P)
        ))

        let shortcut = try XCTUnwrap(GlobalShortcut(event: event))

        XCTAssertEqual(shortcut.keyCode, UInt32(kVK_ANSI_P))
        XCTAssertEqual(shortcut.modifiers, UInt32(cmdKey | optionKey))
        XCTAssertEqual(shortcut.displayName, "⌥⌘P")
    }

    func testShortcutRecordingPreviewShowsHeldModifiers() throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .flagsChanged,
            location: .zero,
            modifierFlags: [.command, .option],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: UInt16(kVK_Option)
        ))

        XCTAssertEqual(GlobalShortcut.recordingDisplayName(for: event), "⌥⌘")
    }

    func testShortcutRecordingPreviewShowsFullChord() throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [.command, .option, .shift],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "n",
            charactersIgnoringModifiers: "n",
            isARepeat: false,
            keyCode: UInt16(kVK_ANSI_N)
        ))

        XCTAssertEqual(GlobalShortcut.recordingDisplayName(for: event), "⌥⇧⌘N")
    }

    func testShortcutRejectsBareKeyEvent() throws {
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: [],
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "n",
            charactersIgnoringModifiers: "n",
            isARepeat: false,
            keyCode: UInt16(kVK_ANSI_N)
        ))

        XCTAssertNil(GlobalShortcut(event: event))
    }

    private func makeDefaults() throws -> (UserDefaults, String) {
        let suiteName = "GlobalShortcutServiceTests-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        return (defaults, suiteName)
    }

    func testFreshInstallRegistersNoShortcuts() throws {
        let (defaults, suiteName) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for hotkey in GlobalShortcutService.Hotkey.allCases {
            XCTAssertNil(hotkey.shortcut(in: defaults), "\(hotkey) should be unset until the user records one")
        }
    }

    func testUpgradeThatNeverRecordedShortcutsStaysUnset() throws {
        let (defaults, suiteName) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        // Other settings exist from an earlier version, but no shortcut was ever saved.
        defaults.set(true, forKey: AppSettings.showDaySectionKey)
        defaults.set(false, forKey: AppSettings.isMutedKey)

        for hotkey in GlobalShortcutService.Hotkey.allCases {
            XCTAssertNil(hotkey.shortcut(in: defaults), "\(hotkey) should be unset when it was never saved")
        }
    }

    func testRecordedShortcutsAreKept() throws {
        let (defaults, suiteName) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let panel = GlobalShortcut(keyCode: UInt32(kVK_ANSI_B), modifiers: UInt32(cmdKey | shiftKey))
        let ask = GlobalShortcut(keyCode: UInt32(kVK_ANSI_K), modifiers: UInt32(cmdKey | controlKey))
        let next = GlobalShortcut(keyCode: UInt32(kVK_ANSI_L), modifiers: UInt32(cmdKey | optionKey | shiftKey))
        defaults.set(panel.rawValue, forKey: AppSettings.panelToggleShortcutKey)
        defaults.set(ask.rawValue, forKey: AppSettings.askShortcutKey)
        AppSettings.setNextBlockedShortcut(next, in: defaults)

        XCTAssertEqual(GlobalShortcutService.Hotkey.togglePanel.shortcut(in: defaults), panel)
        XCTAssertEqual(GlobalShortcutService.Hotkey.ask.shortcut(in: defaults), ask)
        XCTAssertEqual(GlobalShortcutService.Hotkey.nextBlocked.shortcut(in: defaults), next)
    }

    func testExplicitlySavedDefaultComboIsStillRegistered() throws {
        let (defaults, suiteName) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Choosing the suggested combination on purpose (or resetting to it) is a saved choice, not the unset default.
        AppSettings.setNextBlockedShortcut(.defaultNextBlocked, in: defaults)

        XCTAssertEqual(GlobalShortcutService.Hotkey.nextBlocked.shortcut(in: defaults), .defaultNextBlocked)
    }

    func testUnreadableStoredShortcutIsUnset() throws {
        let (defaults, suiteName) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set("not-a-shortcut", forKey: AppSettings.askShortcutKey)

        XCTAssertNil(GlobalShortcutService.Hotkey.ask.shortcut(in: defaults))
    }
}

@MainActor
final class ShortcutResetTests: XCTestCase {
    /// Reset restores "Not set", so the arrow shows for any set shortcut, defaults included, and never for an empty one.
    func testResetArrowShowsForAnySetShortcut() {
        XCTAssertFalse(ShortcutRecorderView.showsReset(nil))
        XCTAssertTrue(ShortcutRecorderView.showsReset(.defaultTogglePanel))
        XCTAssertTrue(ShortcutRecorderView.showsReset(.defaultAsk))
    }
}

@MainActor
final class SetupActionsTests: XCTestCase {
    /// No agent CLI found: "Continue" is the only button; with agents, Skip/Close stays beside Connect.
    func testNoAgentShowsOnlyContinue() {
        XCTAssertFalse(SetupView.showsSecondaryAction(hasAnyAgent: false))
        XCTAssertTrue(SetupView.showsSecondaryAction(hasAnyAgent: true))
    }
}
