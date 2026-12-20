import SwiftUI

struct SettingsAlertsView: View {
    @AppStorage(AppSettings.holdSoundsDuringFocusKey) private var holdSoundsDuringFocus = true
    @AppStorage(AppSettings.quietWhenTerminalFocusedKey) private var quietWhenTerminalFocused = true
    @AppStorage(AppSettings.liveEarsKey) private var liveEars = true
    @AppStorage(AppSettings.stayQuietInPaneKey) private var stayQuietInPane = true
    @AppStorage(AppSettings.waitReminderEnabledKey) private var waitReminderEnabled = false
    @AppStorage(AppSettings.waitReminderMinutesKey) private var waitReminderMinutes = WaitReminderDelay.five.rawValue

    @AppStorage(AppSettings.quietWatchMinutesKey) private var quietWatchMinutes = QuietWatchDelay.five.rawValue

    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsKicker("Sound")

            SoundPickerView()

            SoundPickerView(role: .finished)

            SettingsToggleRow(icon: "moon", title: "Hold finished-agent sounds during Focus", isOn: holdSoundsDuringFocus, action: { holdSoundsDuringFocus.toggle() })

            SettingsToggleRow(icon: "terminal", title: "Quiet while a terminal is in front", hint: "Skips the sound while a terminal app is in front. Turn off to hear every finished reply.", isOn: quietWhenTerminalFocused, action: { quietWhenTerminalFocused.toggle() })

            SettingsToggleRow(icon: "eye.slash", title: "Stay quiet when you're already in that agent's pane", hint: "Skips the glow and sound when its terminal pane is in front.", isOn: stayQuietInPane, action: { stayQuietInPane.toggle() })

            SettingsToggleRow(icon: "hourglass", title: "Remind me once if an agent is still waiting", isOn: waitReminderEnabled, action: { waitReminderEnabled.toggle() })
            if waitReminderEnabled {
                SettingsChoiceRow(
                    title: "Remind after", icon: "timer",
                    selection: Binding(get: { WaitReminderDelay(rawValue: waitReminderMinutes) ?? .five }, set: { waitReminderMinutes = $0.rawValue }),
                    options: WaitReminderDelay.allCases, name: \.label
                )
                .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
            }

            SettingsChoiceRow(
                title: "Mark a working agent quiet after", icon: "zzz",
                selection: Binding(get: { QuietWatchDelay(rawValue: quietWatchMinutes) ?? .five }, set: { quietWatchMinutes = $0.rawValue }),
                options: QuietWatchDelay.allCases, name: \.label,
                hint: "Shows a word like “quiet 5m” in the ears and flock. No sound."
            )

            SettingsKicker("Glow")

            EdgeGlowSettingsView()

            SettingsKicker("Ears")

            SettingsToggleRow(icon: "text.line.first.and.arrowtriangle.forward", title: "Live ears", hint: "Show agent name and status beside the notch.", isOn: liveEars, action: { liveEars.toggle() })

            SettingsRowView(icon: "play.circle", title: "Preview ears") {
                PanelTextAction(title: "Preview", icon: "play.fill", role: .quiet) { EarReadoutController.shared.preview() }
            }
        }
    }
}
