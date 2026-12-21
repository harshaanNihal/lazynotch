import SwiftUI

/// The Day extension's settings.
struct DaySettingsView: View {
    @AppStorage(AppSettings.showFocusInNotchKey) private var showFocus = true
    @AppStorage(AppSettings.holdSoundsDuringFocusKey) private var holdSoundsDuringFocus = true

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsToggleRow(icon: "timer", title: "Show Focus in the notch", isOn: showFocus, action: { showFocus.toggle() })

            SettingsToggleRow(icon: "moon", title: "Hold finished-agent sounds during Focus", isOn: holdSoundsDuringFocus, action: { holdSoundsDuringFocus.toggle() })
        }
    }
}
