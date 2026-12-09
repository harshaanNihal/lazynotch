import SwiftUI

struct SettingsAlertsView: View {
    @AppStorage(AppSettings.holdSoundsDuringFocusKey) private var holdSoundsDuringFocus = true
    @AppStorage(AppSettings.liveEarsKey) private var liveEars = false

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SoundPickerView()

            SettingsToggleRow(icon: "moon", title: "Hold finished-agent sounds during Focus", isOn: holdSoundsDuringFocus, action: { holdSoundsDuringFocus.toggle() })

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            EdgeGlowSettingsView()

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            SettingsToggleRow(icon: "text.line.first.and.arrowtriangle.forward", title: "Live ears: show agent name and status beside the notch", isOn: liveEars, action: { liveEars.toggle() })

            SettingsRowView(icon: "play.circle", title: "Preview ears") {
                PanelPillButton(title: "Preview", systemImage: "play.fill") { EarReadoutController.shared.preview() }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .scrollIndicators(.never)
    }
}
