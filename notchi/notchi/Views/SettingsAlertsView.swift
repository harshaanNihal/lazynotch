import SwiftUI

struct SettingsAlertsView: View {
    @AppStorage(AppSettings.holdSoundsDuringFocusKey) private var holdSoundsDuringFocus = true
    @AppStorage(AppSettings.liveEarsKey) private var liveEars = false
    @AppStorage(AppSettings.stayQuietInPaneKey) private var stayQuietInPane = true
    @AppStorage(AppSettings.waitReminderEnabledKey) private var waitReminderEnabled = false
    @AppStorage(AppSettings.waitReminderMinutesKey) private var waitReminderMinutes = WaitReminderDelay.five.rawValue

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SoundPickerView()

            SettingsToggleRow(icon: "moon", title: "Hold finished-agent sounds during Focus", isOn: holdSoundsDuringFocus, action: { holdSoundsDuringFocus.toggle() })

            VStack(alignment: .leading, spacing: 2) {
                SettingsToggleRow(icon: "eye.slash", title: "Stay quiet when you're already in that agent's pane", isOn: stayQuietInPane, action: { stayQuietInPane.toggle() })
                Text("Skips the glow and sound when its terminal pane is in front.")
                    .panelFont(size: 9)
                    .foregroundColor(TerminalColors.dimmedText)
            }

            SettingsToggleRow(icon: "bell.badge", title: "Remind me once if an agent is still waiting", isOn: waitReminderEnabled, action: { waitReminderEnabled.toggle() })
            if waitReminderEnabled {
                SettingsChoiceRow(
                    title: "Remind after", icon: "timer",
                    selection: Binding(get: { WaitReminderDelay(rawValue: waitReminderMinutes) ?? .five }, set: { waitReminderMinutes = $0.rawValue }),
                    options: WaitReminderDelay.allCases, name: \.label
                )
            }

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            EdgeGlowSettingsView()

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            SettingsToggleRow(icon: "text.line.first.and.arrowtriangle.forward", title: "Live ears: show agent name and status beside the notch", isOn: liveEars, action: { liveEars.toggle() })

            SettingsRowView(icon: "play.circle", title: "Preview ears") {
                PanelPillButton(title: "Preview", systemImage: "play.fill") { EarReadoutController.shared.preview() }
            }
        }
    }
}
