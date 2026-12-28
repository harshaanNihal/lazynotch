import SwiftUI

struct SettingsAlertsView: View {
    @AppStorage(AppSettings.quietWhenTerminalFocusedKey) private var quietWhenTerminalFocused = true
    @AppStorage(AppSettings.liveEarsKey) private var liveEars = true
    @AppStorage(AppSettings.alertCardsKey) private var alertCardsChoice: Bool?
    @AppStorage(AppSettings.stayQuietInPaneKey) private var stayQuietInPane = true
    @AppStorage(AppSettings.waitReminderEnabledKey) private var waitReminderEnabled = false
    @AppStorage(AppSettings.waitReminderMinutesKey) private var waitReminderMinutes = WaitReminderDelay.five.rawValue

    @AppStorage(AppSettings.quietWatchMinutesKey) private var quietWatchMinutes = QuietWatchDelay.five.rawValue

    @Environment(\.panelScale) private var panelScale
    private var quiet: CallQuiet { .shared }
    private var alertCards: Bool { alertCardsChoice ?? ThemeStore.shared.resolved.layout.dropsAlertCards }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsKicker("Sound")

            SoundPickerView()

            SoundPickerView(role: .finished)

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

            SettingsKicker("Quiet")

            SettingsToggleRow(icon: "phone", title: "Quiet during calls", hint: "Hides names and messages and turns sounds off while a call app or browser uses the microphone.", isOn: quiet.duringCalls, action: { quiet.duringCalls.toggle() })

            SettingsToggleRow(icon: "moon", title: "Quiet now", hint: "The same, until you turn it off or quit lazyNotch.", isOn: quiet.quietNow, action: { quiet.quietNow.toggle() })

            SettingsKicker("Ears")

            SettingsToggleRow(icon: "text.line.first.and.arrowtriangle.forward", title: "Live ears", hint: "Show agent name and status beside the notch.", isOn: liveEars, action: { liveEars.toggle() })

            SettingsRowView(icon: "play.circle", title: "Preview ears") {
                PanelTextAction(title: "Preview", icon: "play.fill", role: .quiet) { EarReadoutController.shared.preview() }
            }

            SettingsKicker("Cards")

            SettingsToggleRow(icon: "rectangle.topthird.inset.filled", title: "Alert cards", hint: "A card drops from the notch when an agent needs you, finishes or fails, then leaves by itself.", isOn: alertCards, action: { alertCardsChoice = !alertCards })
        }
    }
}
