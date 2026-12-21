import AppKit
import Carbon.HIToolbox
import Foundation
import Testing
@testable import lazynotch

@MainActor
struct PulseKeysTests {
    @Test func approveAllShortcutNeedsShiftCommandReturnWithoutRepeat() {
        let ret = UInt16(kVK_Return)
        #expect(NotchPanel.isApproveAllShortcut(keyCode: ret, modifiers: [.command, .shift], isRepeat: false))
        #expect(!NotchPanel.isApproveAllShortcut(keyCode: ret, modifiers: [.command, .shift], isRepeat: true))
        #expect(!NotchPanel.isApproveAllShortcut(keyCode: ret, modifiers: [.command], isRepeat: false))
        #expect(!NotchPanel.isApproveAllShortcut(keyCode: ret, modifiers: [.command, .shift, .option], isRepeat: false))
        #expect(!NotchPanel.isApproveAllShortcut(keyCode: UInt16(kVK_ANSI_J), modifiers: [.command, .shift], isRepeat: false))
    }

    @Test func nextWaitingWrapsAndSkipsTheAnswered() {
        let next = GlobalShortcutService.nextWaitingAfterAnswer
        #expect(next(["a", "b", "c"], "a") == "b")
        #expect(next(["a", "b", "c"], "c") == "a")
        #expect(next(["a"], "a") == nil)
        #expect(next([], "a") == nil)
        #expect(next(["b", "c"], "a") == "b")
    }

    @Test func doubleTapNeedsTwoCleanTapsInsideTheWindow() {
        var d = ModifierDoubleTapDetector()
        let ctrl = NSEvent.ModifierFlags.control
        let r1 = d.flagsChanged(ctrl, target: ctrl, at: 0)
        #expect(!r1)
        let r2 = d.flagsChanged([], target: ctrl, at: 0.05)
        #expect(!r2)
        let r3 = d.flagsChanged(ctrl, target: ctrl, at: 0.15)
        #expect(!r3)
        let r4 = d.flagsChanged([], target: ctrl, at: 0.2)
        #expect(r4)
        // Fired once; the next tap starts over.
        let r5 = d.flagsChanged(ctrl, target: ctrl, at: 0.25)
        #expect(!r5)
        let r6 = d.flagsChanged([], target: ctrl, at: 0.3)
        #expect(!r6)
    }

    @Test func doubleTapRejectsSlowTapsOtherKeysAndOtherModifiers() {
        let ctrl = NSEvent.ModifierFlags.control
        var slow = ModifierDoubleTapDetector()
        _ = slow.flagsChanged(ctrl, target: ctrl, at: 0)
        _ = slow.flagsChanged([], target: ctrl, at: 0.05)
        _ = slow.flagsChanged(ctrl, target: ctrl, at: 0.5)
        let r7 = slow.flagsChanged([], target: ctrl, at: 0.55)
        #expect(!r7)

        var keyed = ModifierDoubleTapDetector()
        _ = keyed.flagsChanged(ctrl, target: ctrl, at: 0)
        _ = keyed.flagsChanged([], target: ctrl, at: 0.05)
        keyed.keyPressed()
        _ = keyed.flagsChanged(ctrl, target: ctrl, at: 0.1)
        let r8 = keyed.flagsChanged([], target: ctrl, at: 0.15)
        #expect(!r8)

        var chord = ModifierDoubleTapDetector()
        _ = chord.flagsChanged(ctrl, target: ctrl, at: 0)
        _ = chord.flagsChanged([.control, .shift], target: ctrl, at: 0.02)
        _ = chord.flagsChanged([], target: ctrl, at: 0.05)
        _ = chord.flagsChanged(ctrl, target: ctrl, at: 0.1)
        let r9 = chord.flagsChanged([], target: ctrl, at: 0.15)
        #expect(!r9)
    }

    @Test func settingsDefaults() {
        let defaults = UserDefaults(suiteName: "PulseKeysTests-\(UUID().uuidString)")!
        #expect(AppSettings.advanceToNextWaiting(in: defaults))
        #expect(AppSettings.showKeysOnRequestCards(in: defaults))
        #expect(!AppSettings.doubleTapOpenEnabled(in: defaults))
        #expect(AppSettings.doubleTapModifier(in: defaults) == .control)
        defaults.set("option", forKey: AppSettings.doubleTapModifierKey)
        #expect(AppSettings.doubleTapModifier(in: defaults) == .option)
    }
}

struct KeyboardFocusTests {
    @Test func onlyADeliberateOpenTakesKeys() {
        for mode in KeyboardFocusMode.allCases {
            #expect(!shouldTakeKeyboardFocus(reason: .automatic, setting: mode))
        }
        #expect(!shouldTakeKeyboardFocus(reason: .hover, setting: .whenIOpenIt))
        #expect(!shouldTakeKeyboardFocus(reason: .hover, setting: .never))
        #expect(shouldTakeKeyboardFocus(reason: .hover, setting: .always))
        #expect(shouldTakeKeyboardFocus(reason: .user, setting: .whenIOpenIt))
        #expect(shouldTakeKeyboardFocus(reason: .user, setting: .always))
        #expect(!shouldTakeKeyboardFocus(reason: .user, setting: .never))
    }

    @Test func settingDefaultsToWhenIOpenIt() {
        let defaults = UserDefaults(suiteName: "KeyboardFocusTests")!
        defaults.removePersistentDomain(forName: "KeyboardFocusTests")
        #expect(AppSettings.keyboardFocus(in: defaults) == .whenIOpenIt)
        defaults.set("never", forKey: AppSettings.keyboardFocusKey)
        #expect(AppSettings.keyboardFocus(in: defaults) == .never)
    }
}
