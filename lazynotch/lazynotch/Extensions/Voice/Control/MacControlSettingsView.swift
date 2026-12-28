import SwiftUI

/// "Control the Mac" under Voice typing: the switch, and while it is on the key, how a send is answered, the daily
/// limit and where it works.
struct MacControlSettingsView: View {
    private static let jobChoices = [10, 25, 50, 100, 200]
    private static let keyFieldMinWidth: CGFloat = 180
    private static let keyFieldMaxWidth: CGFloat = 260

    @AppStorage(MacControlStore.switchKey) private var isOn = false
    @AppStorage(MacControlStore.modeKey) private var mode = MacControlRisk.Mode.ask.rawValue
    @AppStorage(MacControlStore.limitKey) private var limit = MacControlCore.defaultJobsPerDay
    @State private var keyInput = ""
    @State private var hasKey = false
    @State private var didFail = false
    @State private var isPickingMode = false
    @State private var isPickingLimit = false

    var body: some View {
        SettingsToggleRow(
            icon: "cursorarrow.click.2", title: "Control the Mac",
            hint: "Hold right Option and right Command together, say what to do, and let go. lazyNotch reads the text of the front window, sends it to Claude and presses buttons there. Esc stops it.",
            isOn: isOn, action: { isOn.toggle() }
        )
        if isOn {
            keyRow
            beforeSending
            jobsPerDay
            SettingsHint("Works in \(MacControlCore.apps.values.sorted().formatted(.list(type: .and))). In Mail, only in a new message. Saying “open” or “close” and an app's name, in English, works for any app and uses no Claude.")
        }
    }

    private var keyRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "key", title: "Claude API key") {
                HStack(spacing: 6) {
                    if didFail {
                        SettingsStatusBadge(text: String(localized: "Couldn't save"), color: TerminalColors.red)
                    }
                    if hasKey {
                        SettingsStatusBadge(text: String(localized: "Saved"), color: TerminalColors.secondaryText)
                        PanelTextAction(title: "Remove", role: .quiet) { save(nil) }
                    } else {
                        keyField
                    }
                }
            }
            SettingsHint("Your own key, not your Claude plan: Anthropic bills each job to it. Paste it and press Return. lazyNotch keeps it in the Keychain.")
        }
        .onAppear { hasKey = KeychainManager.getClaudeAPIKey() != nil }
    }

    private var keyField: some View {
        SecureField("", text: $keyInput, prompt: Text(verbatim: "sk-ant-...").foregroundColor(TerminalColors.dimmedText))
            .textFieldStyle(.plain)
            .settingsTextFieldStyle()
            .frame(minWidth: Self.keyFieldMinWidth, maxWidth: Self.keyFieldMaxWidth)
            .onSubmit {
                let key = keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
                if !key.isEmpty { save(key) }
            }
            .accessibilityLabel(Text("Claude API key"))
    }

    private func save(_ key: String?) {
        didFail = !KeychainManager.setClaudeAPIKey(key)
        guard !didFail else { return }
        hasKey = key != nil
        keyInput = ""
    }

    private var beforeSending: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsPickerHeader(
                icon: "paperplane", title: "Before sending",
                value: mode == MacControlRisk.Mode.auto.rawValue ? String(localized: "Auto-send") : String(localized: "Ask first"),
                isExpanded: isPickingMode, action: { isPickingMode.toggle() }
            )
            if isPickingMode {
                SettingsPicker(rowCount: 2) {
                    modeOption(.ask, String(localized: "Ask first"))
                    modeOption(.auto, String(localized: "Auto-send"))
                }
            }
            SettingsHint("Ask first waits for your yes. Auto-send sends a Mail message 4 seconds after showing it, so you have 4 seconds to notice a wrong recipient; text in the window can sway what gets written. Deleting and other risky presses always ask.")
        }
    }

    private func modeOption(_ value: MacControlRisk.Mode, _ name: String) -> some View {
        SettingsPickerOption(title: name, isSelected: mode == value.rawValue) {
            mode = value.rawValue
            isPickingMode = false
        }
    }

    private var jobsPerDay: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsPickerHeader(
                icon: "number", title: "Jobs per day", value: limit.formatted(),
                isExpanded: isPickingLimit, action: { isPickingLimit.toggle() }
            )
            if isPickingLimit {
                SettingsPicker(rowCount: Self.jobChoices.count) {
                    ForEach(Self.jobChoices, id: \.self) { choice in
                        SettingsPickerOption(title: choice.formatted(), isSelected: limit == choice) {
                            limit = choice
                            isPickingLimit = false
                        }
                    }
                }
            }
        }
    }
}
