import AppKit
import AVFoundation
import Speech
import SwiftUI

/// The Voice typing extension's settings. The only place that asks for the microphone or Accessibility.
struct VoiceSettingsView: View {
    @AppStorage(VoiceStore.languageKey) private var language = ""
    @AppStorage(VoiceStore.tidyKey) private var tidy = false
    @AppStorage(VoiceStore.talkKey) private var talk = false
    @AppStorage(VoiceStore.iTermKey) private var iTerm = false
    @AppStorage(VoiceStore.autoSendKey) private var sendsByItself = true
    @State private var needsITerm = false
    @State private var microphone = AVCaptureDevice.authorizationStatus(for: .audio)
    @State private var isTrusted = ModifierDoubleTapService.isTrusted()
    @State private var languages: [(id: String, name: String)] = []
    @State private var isPickingLanguage = false

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            if #available(macOS 26, *) {
                settings
            }
        }
    }

    @available(macOS 26, *)
    @ViewBuilder
    private var settings: some View {
        SettingsHint("Hold the right Option key, speak, and let go. Esc cancels.")

        permissionRow(icon: "mic", title: "Microphone", isAllowed: microphone == .authorized, action: allowMicrophone)
        permissionRow(icon: "accessibility", title: "Accessibility", isAllowed: isTrusted, action: allowAccessibility)

        VStack(alignment: .leading, spacing: 0) {
            SettingsPickerHeader(
                icon: "globe", title: "Language", value: languageName,
                isExpanded: isPickingLanguage, action: { isPickingLanguage.toggle() }
            )
            if isPickingLanguage {
                SettingsPicker(rowCount: languages.count + 1) {
                    option("", String(localized: "Same as this Mac"))
                    ForEach(languages, id: \.id) { option($0.id, $0.name) }
                }
            }
        }

        SettingsToggleRow(
            icon: "paperplane", title: "Talk to agents",
            hint: "Hold the right Command key, speak, and let go. The words are sent to an agent after a short countdown; Esc stops it. Works in Herdr, tmux and WezTerm. When an agent asks a question, your words answer it instead.",
            isOn: talk, action: { talk.toggle() }
        )
        if talk {
            SettingsToggleRow(
                icon: "timer", title: "Send by itself after a moment",
                hint: "Messages and answers go after a short countdown. Off: press Return to send.",
                isOn: sendsByItself, action: { sendsByItself.toggle() }
            )
            SettingsToggleRow(
                icon: "terminal", title: "Type into iTerm2",
                hint: "lazyNotch types your spoken message into the agent's iTerm2 tab and presses Return. Needs Terminal tabs on.",
                isOn: iTerm, action: toggleITerm
            )
            if needsITerm { SettingsHint("Open iTerm2, then switch this on, so macOS can ask.") }
            if iTerm, TerminalAutomationDenials.shared.denied.contains(TerminalBackends.itermBundleId) {
                SettingsHint("Allow iTerm2 under System Settings › Privacy & Security › Automation.")
            }
        }

        MacControlSettingsView()

        SettingsToggleRow(
            icon: "wand.and.stars", title: "Tidy with Claude",
            hint: "Fixes punctuation and filler words. Sends the text to Anthropic and uses a little of your Claude plan.",
            isOn: tidy, action: { tidy.toggle() }
        )
        .task {
            languages = await SpeechTranscriber.supportedLocales
                .map { (id: $0.identifier, name: Locale.current.localizedString(forIdentifier: $0.identifier) ?? $0.identifier) }
                .sorted { $0.name < $1.name }
        }
        .onAppear(perform: refresh)
        // Coming back from System Settings.
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification)) { _ in
            refresh()
        }
    }

    /// This click is the only place the Automation question for iTerm2 is asked.
    private func toggleITerm() {
        needsITerm = false
        guard !iTerm else { return iTerm = false }
        Task {
            let status = await Task.detached { VoiceSender.iTermPermission(ask: true) }.value
            guard status != OSStatus(procNotFound) else { return needsITerm = true }
            iTerm = true
            let denied = status == OSStatus(errAEEventNotPermitted)
            TerminalAutomationDenials.shared.record(
                .init(value: denied ? nil : "ok", errorNumber: denied ? TerminalBackends.AppleScriptOutcome.automationDeniedError : nil),
                forApp: TerminalBackends.itermBundleId
            )
        }
    }

    private var languageName: String {
        languages.first { $0.id == language }?.name ?? String(localized: "Same as this Mac")
    }

    private func option(_ id: String, _ name: String) -> some View {
        SettingsPickerOption(title: name, isSelected: language == id) {
            language = id
            isPickingLanguage = false
            VoiceStore.shared.prepareModel()
        }
    }

    private func permissionRow(icon: String, title: LocalizedStringKey, isAllowed: Bool, action: @escaping () -> Void) -> some View {
        SettingsRowView(icon: icon, title: title) {
            if isAllowed {
                SettingsStatusBadge(text: String(localized: "Allowed"), color: TerminalColors.secondaryText)
            } else {
                PanelTextAction(title: "Allow", role: .alive, action: action)
            }
        }
    }

    private func refresh() {
        microphone = AVCaptureDevice.authorizationStatus(for: .audio)
        isTrusted = ModifierDoubleTapService.isTrusted()
    }

    private func allowMicrophone() {
        if microphone == .notDetermined {
            Task {
                await AVCaptureDevice.requestAccess(for: .audio)
                refresh()
            }
        } else {
            open("Privacy_Microphone")
        }
    }

    private func allowAccessibility() {
        // The system prompt shows once; after that only System Settings can grant it.
        if !ModifierDoubleTapService.isTrusted(prompt: true) { open("Privacy_Accessibility") }
    }

    private func open(_ anchor: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }
}
