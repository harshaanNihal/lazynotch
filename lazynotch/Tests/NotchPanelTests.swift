import AppKit
import Carbon.HIToolbox
import XCTest
@testable import lazynotch

final class NotchPanelTests: XCTestCase {
    func testMiniaturizeShortcutMatchesCommandMAndCommandOptionM() throws {
        XCTAssertTrue(NotchPanel.isMiniaturizeShortcut(try keyEvent(keyCode: kVK_ANSI_M, modifiers: [.command])))
        XCTAssertTrue(NotchPanel.isMiniaturizeShortcut(try keyEvent(keyCode: kVK_ANSI_M, modifiers: [.command, .option])))
    }

    func testMiniaturizeShortcutIgnoresOtherKeyCombinations() throws {
        XCTAssertFalse(NotchPanel.isMiniaturizeShortcut(try keyEvent(keyCode: kVK_ANSI_M, modifiers: [])))
        XCTAssertFalse(NotchPanel.isMiniaturizeShortcut(try keyEvent(keyCode: kVK_ANSI_M, modifiers: [.option])))
        XCTAssertFalse(NotchPanel.isMiniaturizeShortcut(try keyEvent(keyCode: kVK_ANSI_M, modifiers: [.command, .shift])))
        XCTAssertFalse(NotchPanel.isMiniaturizeShortcut(try keyEvent(keyCode: kVK_ANSI_N, modifiers: [.command, .option])))
    }

    func testPanelShortcutsRequireExpandedKeyPanelWithoutTextFieldFocus() {
        XCTAssertTrue(NotchPanel.canHandlePanelShortcut(isExpanded: true, isKeyWindow: true, firstResponder: nil))
        XCTAssertFalse(NotchPanel.canHandlePanelShortcut(isExpanded: false, isKeyWindow: true, firstResponder: nil))
        XCTAssertFalse(NotchPanel.canHandlePanelShortcut(isExpanded: true, isKeyWindow: false, firstResponder: nil))
        XCTAssertFalse(NotchPanel.canHandlePanelShortcut(isExpanded: true, isKeyWindow: true, firstResponder: NSTextView()))
        XCTAssertFalse(NotchPanel.canHandlePanelShortcut(isExpanded: true, isKeyWindow: true, firstResponder: NSTextField()))
    }

    @MainActor
    func testNotchPanelRejectsPreviewPanelControlWhenScreensTabIsHidden() {
        ClipStore.shared.isPageVisible = false
        let panel = NotchPanel(frame: .zero)
        XCTAssertFalse(panel.acceptsPreviewPanelControl(nil))
    }

    private func keyEvent(keyCode: Int, modifiers: NSEvent.ModifierFlags) throws -> NSEvent {
        try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            characters: "",
            charactersIgnoringModifiers: "",
            isARepeat: false,
            keyCode: UInt16(keyCode)
        ))
    }

    func testAHeldCommandReturnOrDeleteAnswersOnlyOnce() {
        XCTAssertEqual(NotchPanel.answerNotification(keyCode: UInt16(kVK_Return), isRepeat: false), .notchDeckApprovePermission)
        XCTAssertEqual(NotchPanel.answerNotification(keyCode: UInt16(kVK_ANSI_KeypadEnter), isRepeat: false), .notchDeckApprovePermission)
        XCTAssertEqual(NotchPanel.answerNotification(keyCode: UInt16(kVK_Delete), isRepeat: false), .notchDeckDenyPermission)
        for key in [kVK_Return, kVK_ANSI_KeypadEnter, kVK_Delete] {
            XCTAssertNil(NotchPanel.answerNotification(keyCode: UInt16(key), isRepeat: true))
        }
    }
}
