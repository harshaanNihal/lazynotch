import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class NotesTextViewTests: XCTestCase {
    private final class Box {
        var text: String
        var ticks: [NotesTaskTick] = []
        init(_ text: String) { self.text = text }
    }

    private var window: NSWindow?

    override func tearDown() {
        window = nil
        super.tearDown()
    }

    private func host(
        _ box: Box,
        doneIds: Set<String> = [],
        onCommandReturn: @escaping (Int) -> NotesCommandReturn = { _ in .ignored }
    ) throws -> NSTextView {
        let view = NotesTextView(
            text: Binding(get: { box.text }, set: { box.text = $0 }),
            linkedLines: PlannerNotes.linkedLines(in: box.text, links: ["Ship it": "r1"]),
            doneIds: doneIds,
            font: .systemFont(ofSize: 13),
            textColor: .white,
            linkColor: .gray,
            accessibilityLabel: "Notes",
            onCommandReturn: onCommandReturn,
            onOpenReminder: { _ in },
            onTicks: { box.ticks = $0 }
        )
        let hosting = NSHostingView(rootView: view.frame(width: 300, height: 200))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        self.window = window
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        return try XCTUnwrap(Self.textView(in: hosting))
    }

    private static func textView(in view: NSView) -> NSTextView? {
        if let textView = view as? NSTextView { return textView }
        return view.subviews.lazy.compactMap { textView(in: $0) }.first
    }

    func testEditorFillsItsAreaAndLinksTheArrow() throws {
        let box = Box("→ Ship it")
        let textView = try host(box, doneIds: ["r1"])
        XCTAssertGreaterThan(textView.frame.width, 250)
        XCTAssertGreaterThanOrEqual(textView.frame.height, 190)
        XCTAssertEqual(textView.textStorage?.attribute(.link, at: 0, effectiveRange: nil) as? String, "r1")
        XCTAssertNil(textView.textStorage?.attribute(.link, at: 2, effectiveRange: nil))

        XCTAssertEqual(box.ticks.map(\.id), ["r1"])
        let point = try XCTUnwrap(box.ticks.first?.point)
        XCTAssertTrue((1...300).contains(point.x) && (0...200).contains(point.y), "\(point)")
    }

    func testTypingReachesTheBinding() throws {
        let box = Box("plan")
        let textView = try host(box)
        textView.setSelectedRange(NSRange(location: 4, length: 0))
        textView.insertText("s", replacementRange: NSRange(location: NSNotFound, length: 0))
        XCTAssertEqual(box.text, "plans")
    }

    func testCommandReturnReplacesTextAndSetsTheCaret() throws {
        let box = Box("ship it")
        var caretSeen: Int?
        let textView = try host(box) { caret in
            caretSeen = caret
            return .replaced(text: "→ ship it", caret: 9)
        }
        textView.setSelectedRange(NSRange(location: 7, length: 0))
        let event = try XCTUnwrap(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
            windowNumber: window?.windowNumber ?? 0, context: nil,
            characters: "\r", charactersIgnoringModifiers: "\r", isARepeat: false, keyCode: 36
        ))
        textView.keyDown(with: event)
        XCTAssertEqual(caretSeen, 7)
        XCTAssertEqual(box.text, "→ ship it")
        XCTAssertEqual(textView.selectedRange().location, 9)
        XCTAssertEqual(textView.undoManager?.canUndo, true)
    }
}
