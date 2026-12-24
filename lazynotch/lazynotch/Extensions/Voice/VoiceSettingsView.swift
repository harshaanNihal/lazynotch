import AppKit
import AVFoundation
import Speech
import SwiftUI

/// The Voice typing extension's settings. The only place that asks for the microphone or Accessibility.
struct VoiceSettingsView: View {
    @AppStorage(VoiceStore.languageKey) private var language = ""
    @AppStorage(VoiceStore.tidyKey) private var tidy = false
    @State private var microphone = AVCaptureDevice.authorizationStatus(for: .audio)
    @State private var isTrusted = ModifierDoubleTapService.isTrusted()
    @State private var languages: [(id: String, name: String)] = []
    @State private var isPickingLanguage = false

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            if #available(macOS 26, *) {
                settings
            } else {
                SettingsHint("Voice typing needs macOS 26.")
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
        VoiceStore.shared.refreshMonitor()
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
