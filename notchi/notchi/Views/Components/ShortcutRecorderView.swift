import AppKit
import Carbon.HIToolbox
import SwiftUI

struct ShortcutRecorderView: View {
    enum KeyAction: Equatable { case cancel, clear, record }

    /// What a key pressed while recording means: Escape cancels, a bare Delete clears, anything else is a candidate shortcut.
    static func action(for keyCode: UInt16, modifiers: NSEvent.ModifierFlags) -> KeyAction {
        if keyCode == UInt16(kVK_Escape) { return .cancel }
        let isDelete = keyCode == UInt16(kVK_Delete) || keyCode == UInt16(kVK_ForwardDelete)
        if isDelete, modifiers.intersection([.command, .option, .control, .shift]).isEmpty { return .clear }
        return .record
    }

    /// Hotkeys are off by default, so reset means "Not set": the arrow shows whenever a shortcut is set.
    static func showsReset(_ shortcut: GlobalShortcut?) -> Bool { shortcut != nil }

    private static let recordingPrompt = String(localized: "Press keys")

    let title: LocalizedStringKey
    /// Nil until the user records one; the button then reads "Not set" and still records on press.
    let shortcut: GlobalShortcut?
    var onBeginRecording: () -> Void = {}
    var onCancelRecording: () -> Void = {}
    /// A bare Delete while recording, or the reset arrow: back to "Not set".
    var onClear: () -> Void = {}
    var onShortcutChange: (GlobalShortcut) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @State private var isRecording = false
    @State private var didRejectLastKey = false
    @State private var recordingPreview = Self.recordingPrompt

    var body: some View {
        HStack(spacing: 4) {
            if Self.showsReset(shortcut) {
                Button(action: resetShortcut) {
                    Image(systemName: "arrow.counterclockwise")
                        .panelIcon(size: 10, weight: .semibold)
                        .foregroundColor(TerminalColors.dimmedText)
                        .frame(width: 24 * panelScale, height: 24 * panelScale)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .help("Reset shortcut")
                .accessibilityLabel(Text("Reset shortcut"))
            }

            Button(action: beginRecording) {
                Text(buttonText)
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(buttonForeground)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
                    .frame(minHeight: 24 * panelScale)
                    .background(buttonBackground)
                    .cornerRadius(themedRadius(6))
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(Text(title))
            .accessibilityValue(buttonText)
            .accessibilityHint(Text("Press to record a new shortcut. Delete clears it."))
            .modifier(HorizontalShake(animatableData: didRejectLastKey ? 1 : 0))
        }
        .background {
            if isRecording {
                ShortcutCaptureView(
                    onCapture: captureShortcut,
                    onCancel: cancelRecording,
                    onClear: clearShortcut,
                    onPreview: updateRecordingPreview,
                    onReject: rejectShortcut
                )
                .frame(width: 1, height: 1)
                .opacity(0.01)
            }
        }
        .onDisappear {
            guard isRecording else { return }
            isRecording = false
            onCancelRecording()
        }
    }

    private var buttonText: String {
        if isRecording {
            return recordingPreview
        }
        return shortcut?.displayName ?? String(localized: "Not set")
    }

    private var buttonForeground: Color {
        isRecording ? NightPalette.glowInk : TerminalColors.primaryText
    }

    private var buttonBackground: Color {
        isRecording ? NightPalette.glowInk.opacity(0.15) : NightPalette.ink.opacity(0.09)
    }

    private func beginRecording() {
        guard !isRecording else { return }
        didRejectLastKey = false
        recordingPreview = Self.recordingPrompt
        isRecording = true
        AccessibilityNotification.Announcement(String(localized: "Recording shortcut. Press the new keys, or Escape to cancel.")).post()
        onBeginRecording()
    }

    private func captureShortcut(_ newShortcut: GlobalShortcut) {
        isRecording = false
        didRejectLastKey = false
        recordingPreview = Self.recordingPrompt
        AccessibilityNotification.Announcement(String(localized: "Shortcut set to \(newShortcut.displayName)")).post()
        onShortcutChange(newShortcut)
    }

    private func clearShortcut() {
        isRecording = false
        didRejectLastKey = false
        recordingPreview = Self.recordingPrompt
        AccessibilityNotification.Announcement(String(localized: "Shortcut cleared")).post()
        onClear()
    }

    private func cancelRecording() {
        // Losing focus also cancels, after a capture or Escape has already ended the recording.
        guard isRecording else { return }
        AccessibilityNotification.Announcement(String(localized: "Shortcut recording cancelled")).post()
        isRecording = false
        didRejectLastKey = false
        recordingPreview = Self.recordingPrompt
        onCancelRecording()
    }

    private func resetShortcut() {
        AccessibilityNotification.Announcement(String(localized: "Shortcut cleared")).post()
        onClear()
    }

    private func rejectShortcut() {
        NSSound.beep()
        let style = ThemeStore.shared.resolved.motion
        guard style != .still, !reduceMotion else { return }
        withAnimation(.linear(duration: 0.12)) {
            didRejectLastKey = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            didRejectLastKey = false
        }
    }

    private func updateRecordingPreview(_ preview: String?) {
        recordingPreview = preview ?? Self.recordingPrompt
    }
}

private struct ShortcutCaptureView: NSViewRepresentable {
    var onCapture: (GlobalShortcut) -> Void
    var onCancel: () -> Void
    var onClear: () -> Void
    var onPreview: (String?) -> Void
    var onReject: () -> Void

    func makeNSView(context: Context) -> CaptureView {
        let view = CaptureView()
        view.onCapture = onCapture
        view.onCancel = onCancel
        view.onClear = onClear
        view.onPreview = onPreview
        view.onReject = onReject
        return view
    }

    func updateNSView(_ nsView: CaptureView, context: Context) {
        nsView.onCapture = onCapture
        nsView.onCancel = onCancel
        nsView.onClear = onClear
        nsView.onPreview = onPreview
        nsView.onReject = onReject

        DispatchQueue.main.async {
            guard nsView.superview != nil else { return }
            nsView.window?.makeFirstResponder(nsView)
        }
    }

    final class CaptureView: NSView {
        var onCapture: (GlobalShortcut) -> Void = { _ in }
        var onCancel: () -> Void = {}
        var onClear: () -> Void = {}
        var onPreview: (String?) -> Void = { _ in }
        var onReject: () -> Void = {}

        override var acceptsFirstResponder: Bool { true }

        override func resignFirstResponder() -> Bool {
            onCancel()
            return super.resignFirstResponder()
        }

        override func keyDown(with event: NSEvent) {
            switch ShortcutRecorderView.action(for: event.keyCode, modifiers: event.modifierFlags) {
            case .cancel:
                onCancel()
                return
            case .clear:
                onClear()
                return
            case .record:
                break
            }

            guard let shortcut = GlobalShortcut(event: event) else {
                onPreview(GlobalShortcut.recordingDisplayName(for: event))
                onReject()
                return
            }

            onCapture(shortcut)
        }

        override func flagsChanged(with event: NSEvent) {
            onPreview(GlobalShortcut.recordingDisplayName(for: event))
        }
    }
}

private struct HorizontalShake: GeometryEffect {
    var travelDistance: CGFloat = 3
    var cyclesPerUnit: CGFloat = 1
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(
            CGAffineTransform(
                translationX: travelDistance * sin(animatableData * .pi * 2 * cyclesPerUnit),
                y: 0
            )
        )
    }
}
