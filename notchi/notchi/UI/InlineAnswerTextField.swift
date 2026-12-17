import AppKit
import SwiftUI

struct InlineAnswerTextField: NSViewRepresentable {
    static let baseFontSize: CGFloat = 10

    @Binding var text: String
    let isFocused: Bool
    let panelScale: CGFloat
    var placeholder = String(localized: "Type answer")
    /// Esc inside the field; when nil Esc falls through to the panel.
    var onCancel: (() -> Void)?
    let onSubmit: (String) -> Void

    private var scaledFontSize: CGFloat {
        Self.baseFontSize * PanelTypography.fontScale(panelScale: panelScale)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSTextField {
        let textField = SubmittingTextField(string: text)
        textField.delegate = context.coordinator
        textField.target = context.coordinator
        textField.action = #selector(Coordinator.submitFromAction(_:))
        textField.onSubmitText = { submittedText in
            context.coordinator.submit(submittedText)
        }
        textField.isBezeled = false
        textField.isBordered = false
        textField.drawsBackground = false
        textField.focusRingType = .default
        textField.placeholderAttributedString = NSAttributedString(
            string: placeholder,
            attributes: [.foregroundColor: NSColor(TerminalColors.dimmedText), .font: ThemeStore.shared.resolved.typography.nsFont(size: scaledFontSize)]
        )
        textField.font = ThemeStore.shared.resolved.typography.nsFont(size: scaledFontSize)
        textField.textColor = NSColor(NightPalette.ink)
        textField.lineBreakMode = .byTruncatingTail
        textField.cell?.usesSingleLineMode = true
        textField.cell?.wraps = false
        textField.cell?.isScrollable = true
        return textField
    }

    func updateNSView(_ textField: NSTextField, context: Context) {
        context.coordinator.parent = self
        textField.font = ThemeStore.shared.resolved.typography.nsFont(size: scaledFontSize)
        textField.textColor = NSColor(NightPalette.ink)
        if let textField = textField as? SubmittingTextField {
            textField.onSubmitText = { submittedText in
                context.coordinator.submit(submittedText)
            }
        }

        if textField.stringValue != text {
            textField.stringValue = text
        }

        guard isFocused else { return }
        Task { @MainActor in
            guard textField.window?.firstResponder !== textField.currentEditor() else { return }
            textField.window?.makeFirstResponder(textField)
            textField.currentEditor()?.selectedRange = NSRange(location: textField.stringValue.count, length: 0)
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: InlineAnswerTextField

        init(_ parent: InlineAnswerTextField) {
            self.parent = parent
        }

        // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
        nonisolated deinit {}

        func controlTextDidChange(_ notification: Notification) {
            guard let textField = notification.object as? NSTextField else { return }
            parent.text = textField.stringValue
        }

        @objc func submitFromAction(_ sender: NSTextField) {
            (sender as? SubmittingTextField)?.submitCurrentText(sender.stringValue)
        }

        func submit(_ submittedText: String) {
            parent.text = submittedText
            parent.onSubmit(submittedText)
        }

        func control(
            _ control: NSControl,
            textView: NSTextView,
            doCommandBy commandSelector: Selector
        ) -> Bool {
            if commandSelector == #selector(NSResponder.cancelOperation(_:)), let onCancel = parent.onCancel {
                onCancel()
                return true
            }
            guard commandSelector == #selector(NSResponder.insertNewline(_:)) ||
                commandSelector == #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)),
                let textField = control as? SubmittingTextField
            else {
                return false
            }
            textField.submitCurrentText(textView.string)
            return true
        }
    }

    private final class SubmittingTextField: NSTextField {
        var onSubmitText: ((String) -> Void)?
        private var didSubmitCurrentEditingSession = false

        // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
        nonisolated deinit {}

        func submitCurrentText(_ text: String) {
            didSubmitCurrentEditingSession = true
            onSubmitText?(text)
        }

        override func textDidEndEditing(_ notification: Notification) {
            let movement = notification.userInfo?["NSTextMovement"] as? Int
            if movement == NSReturnTextMovement, !didSubmitCurrentEditingSession {
                submitCurrentText(currentEditor()?.string ?? stringValue)
            }

            didSubmitCurrentEditingSession = false
            super.textDidEndEditing(notification)
        }
    }
}
