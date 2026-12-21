import AppKit
import Carbon.HIToolbox
import XCTest
@testable import lazynotch

final class ShortcutRecorderTests: XCTestCase {
    private func action(_ key: Int, _ modifiers: NSEvent.ModifierFlags = []) -> ShortcutRecorderView.KeyAction {
        ShortcutRecorderView.action(for: UInt16(key), modifiers: modifiers)
    }

    func testEscapeCancelsAndABareDeleteClears() {
        XCTAssertEqual(action(kVK_Escape), .cancel)
        XCTAssertEqual(action(kVK_Delete), .clear)
        XCTAssertEqual(action(kVK_ForwardDelete), .clear)
    }

    func testAModifiedDeleteIsStillACandidateShortcut() {
        XCTAssertEqual(action(kVK_Delete, .command), .record)
        XCTAssertEqual(action(kVK_Delete, [.control, .shift]), .record)
        XCTAssertEqual(action(kVK_ANSI_K, .command), .record)
    }

    func testEscapeStillCancelsWithModifiers() {
        XCTAssertEqual(action(kVK_Escape, .command), .cancel)
    }
}
