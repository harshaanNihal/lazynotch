import SwiftUI

/// The Day extension's settings.
struct DaySettingsView: View {
    @AppStorage(AppSettings.showFocusInNotchKey) private var showFocus = true
    @AppStorage(AppSettings.holdSoundsDuringFocusKey) private var holdSoundsDuringFocus = true

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsToggleRow(icon: "timer", title: "Show Focus in the notch", hint: "Shows your Focus timer beside the notch while it runs.", isOn: showFocus, action: { showFocus.toggle() })

            SettingsToggleRow(icon: "moon", title: "Hold finished-agent sounds during Focus", hint: "Finished agents stay quiet until your focus session ends.", isOn: holdSoundsDuringFocus, action: { holdSoundsDuringFocus.toggle() })
        }
    }
}
