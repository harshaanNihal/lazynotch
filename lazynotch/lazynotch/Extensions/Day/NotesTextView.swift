import AppKit
import SwiftUI

/// Where a done "→" line ends, in the editor's visible coordinates, so a tick can sit after it.
struct NotesTaskTick: Identifiable, Equatable {
    let id: String
    let title: String
    let point: CGPoint
}

enum NotesCommandReturn {
    case ignored, handled
    case replaced(text: String, caret: Int)
}

/// The Notes editor: plain text whose "→" task lines link to their reminders.
/// A TextEditor cannot make one glyph clickable or say where a line ends, so this wraps NSTextView.
struct NotesTextView: NSViewRepresentable {
    @Binding var text: String
    let linkedLines: [PlannerNotes.LinkedLine]
    let doneIds: Set<String>
    let font: NSFont
    let textColor: NSColor
    let linkColor: NSColor
    var isLightAppearance: Bool = false
    /// False when the notes file couldn't be read, so typing would be thrown away.
    var isEditable: Bool = true
    let accessibilityLabel: String
    var onCommandReturn: (_ caret: Int) -> NotesCommandReturn
    var onSendLine: (_ caret: Int) -> NotesCommandReturn = { _ in .ignored }
    var onOpenReminder: (String) -> Void
    var onTicks: ([NotesTaskTick]) -> Void

    /// The text's own indent inside the view, which Day's inset accounts for.
    static let lineFragmentPadding: CGFloat = 5

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.appearance = NSAppearance(named: isLightAppearance ? .aqua : .darkAqua)

        // TextKit 1, since the ticks read line geometry from the layout manager.
        let textView = CommandReturnTextView(usingTextLayoutManager: false)
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isEditable = isEditable
        textView.drawsBackground = false
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.lineFragmentPadding = Self.lineFragmentPadding
        textView.delegate = context.coordinator
        textView.onCommandReturn = { [weak coordinator = context.coordinator] in coordinator?.commandReturn() ?? false }
        textView.onSendLine = { [weak coordinator = context.coordinator] in coordinator?.commandReturn(sendsLine: true) ?? false }
        textView.setAccessibilityLabel(accessibilityLabel)
        textView.setAccessibilityHelp(String(localized: "Press Command Return to turn a line into a task, or Shift Command Return to send a line to an agent."))
        textView.string = text
        scrollView.documentView = textView

        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            context.coordinator, selector: #selector(Coordinator.layoutChanged),
            name: NSView.boundsDidChangeNotification, object: scrollView.contentView
        )
        NotificationCenter.default.addObserver(
            context.coordinator, selector: #selector(Coordinator.layoutChanged),
            name: NSView.frameDidChangeNotification, object: textView
        )
        NotificationCenter.default.addObserver(
            context.coordinator, selector: #selector(Coordinator.scrollViewResized),
            name: NSView.frameDidChangeNotification, object: scrollView
        )
        context.coordinator.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        scrollView.appearance = NSAppearance(named: isLightAppearance ? .aqua : .darkAqua)
        guard let textView = coordinator.textView else { return }
        textView.isEditable = isEditable
        if textView.string != text {
            let selection = textView.selectedRange()
            textView.string = text
            textView.setSelectedRange(NSRange(location: min(selection.location, (text as NSString).length), length: 0))
            coordinator.styleKey = nil
        }
        coordinator.applyStyle()
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: Coordinator) {
        NotificationCenter.default.removeObserver(coordinator)
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: NotesTextView
        weak var textView: NSTextView?
        private var lastTicks: [NotesTaskTick] = []
        /// What the storage was last styled with; typing that moves no link and changes no token skips the whole-document restyle.
        var styleKey: StyleKey?

        struct StyleKey: Equatable {
            let font: NSFont
            let textColor: NSColor
            let linkColor: NSColor
            let links: [PlannerNotes.LinkedLine]
        }

        init(_ parent: NotesTextView) { self.parent = parent }

        private var plainAttributes: [NSAttributedString.Key: Any] {
            [.font: parent.font, .foregroundColor: parent.textColor]
        }

        func applyStyle() {
            // Restyling mid-composition would break Japanese, Korean and Chinese input.
            guard let textView, let storage = textView.textStorage, !textView.hasMarkedText() else { return }
            let key = StyleKey(font: parent.font, textColor: parent.textColor, linkColor: parent.linkColor, links: parent.linkedLines)
            if key != styleKey {
                styleKey = key
                let whole = NSRange(location: 0, length: storage.length)
                storage.beginEditing()
                storage.setAttributes(plainAttributes, range: whole)
                for linked in parent.linkedLines where NSMaxRange(linked.arrow) <= storage.length {
                    storage.addAttribute(.link, value: linked.reminderId, range: linked.arrow)
                }
                storage.endEditing()
            }
            textView.typingAttributes = plainAttributes
            textView.linkTextAttributes = [.foregroundColor: parent.linkColor, .cursor: NSCursor.pointingHand]
            textView.insertionPointColor = parent.textColor
            layoutChanged()
        }

        /// The text view fills the visible area, so a click below a short note still lands in it.
        @objc func scrollViewResized() {
            guard let textView, let scrollView = textView.enclosingScrollView else { return }
            textView.minSize = NSSize(width: 0, height: scrollView.contentSize.height)
            textView.sizeToFit()
        }

        @objc func layoutChanged() {
            guard let textView, let layoutManager = textView.layoutManager, let container = textView.textContainer,
                  let clip = textView.enclosingScrollView?.contentView
            else { return }
            let length = (textView.string as NSString).length
            let ticks: [NotesTaskTick] = parent.linkedLines.compactMap { linked in
                guard parent.doneIds.contains(linked.reminderId), linked.line.length > 0, NSMaxRange(linked.line) <= length else { return nil }
                let lastChar = NSRange(location: NSMaxRange(linked.line) - 1, length: 1)
                let glyphs = layoutManager.glyphRange(forCharacterRange: lastChar, actualCharacterRange: nil)
                let rect = layoutManager.boundingRect(forGlyphRange: glyphs, in: container)
                let origin = textView.textContainerOrigin
                let visibleY = rect.midY + origin.y - clip.bounds.minY
                guard visibleY >= 0, visibleY <= clip.bounds.height else { return nil }
                let rawX = rect.maxX + origin.x - clip.bounds.minX
                let clampedX = min(rawX, max(0, clip.bounds.width - 18))
                return NotesTaskTick(
                    id: linked.reminderId,
                    title: linked.title,
                    point: CGPoint(x: clampedX, y: visibleY)
                )
            }
            guard ticks != lastTicks else { return }
            lastTicks = ticks
            let onTicks = parent.onTicks
            DispatchQueue.main.async { onTicks(ticks) }
        }

        func textDidChange(_ notification: Notification) {
            guard let textView else { return }
            parent.text = textView.string
        }

        func textView(_ textView: NSTextView, clickedOnLink link: Any, at charIndex: Int) -> Bool {
            guard let id = link as? String else { return false }
            parent.onOpenReminder(id)
            return true
        }

        func commandReturn(sendsLine: Bool = false) -> Bool {
            guard let textView else { return false }
            let caret = textView.selectedRange().location
            switch sendsLine ? parent.onSendLine(caret) : parent.onCommandReturn(caret) {
            case .ignored:
                return false
            case .handled:
                return true
            case .replaced(let newText, let caret):
                let whole = NSRange(location: 0, length: (textView.string as NSString).length)
                // Through shouldChangeText so the conversion is one undoable edit.
                if textView.shouldChangeText(in: whole, replacementString: newText) {
                    textView.replaceCharacters(in: whole, with: newText)
                    textView.didChangeText()
                }
                textView.setSelectedRange(NSRange(location: caret, length: 0))
                styleKey = nil
                return true
            }
        }
    }
}

private final class CommandReturnTextView: NSTextView {
    var onCommandReturn: () -> Bool = { false }
    var onSendLine: () -> Bool = { false }

    override func keyDown(with event: NSEvent) {
        let isReturn = event.keyCode == 36 || event.keyCode == 76
        let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if isReturn, modifiers == .command, onCommandReturn() { return }
        if isReturn, modifiers == [.command, .shift], onSendLine() { return }
        super.keyDown(with: event)
    }

    /// Esc would open the word-completion popup; here it closes the panel like everywhere else.
    override func cancelOperation(_ sender: Any?) {
        if hasMarkedText() { super.cancelOperation(sender); return }
        NotificationCenter.default.post(name: .lazyNotchShouldCollapse, object: nil)
    }
}
