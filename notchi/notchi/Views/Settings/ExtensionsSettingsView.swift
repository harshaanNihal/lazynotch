import SwiftUI

/// Every feature beyond Fleet and every extra theme, each with one switch.
struct ExtensionsSettingsView: View {
    @Binding var path: [SettingsScreen]
    /// Bumped on any defaults change, so the rows follow a switch flipped elsewhere (Setup, Privacy).
    @State private var revision = 0

    var body: some View {
        let _ = revision
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SectionDeckPreview()

            SettingsKicker("Features")
            ForEach(Extensions.all) { feature in
                featureRow(feature)
            }

            SettingsKicker("Themes")
            ForEach(ThemeExtension.all) { ext in
                themeRow(ext)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in revision &+= 1 }
    }

    @ViewBuilder
    private func featureRow(_ feature: FeatureExtension) -> some View {
        let on = feature.id.isOn()
        let blocked = !on && !feature.isAvailable()
        SettingsToggleRow(
            icon: feature.symbol,
            title: LocalizedStringKey(feature.name),
            hint: LocalizedStringKey(blocked ? feature.requirement ?? feature.summary : feature.summary),
            isOn: on,
            action: { Extensions.set(feature.id, on: !on) }
        )
        .disabled(blocked)
        if on, let screen = feature.settings {
            SettingsNavigationRow(icon: "slider.horizontal.3", title: "Settings") { path.append(screen) }
        }
    }

    private func themeRow(_ ext: ThemeExtension) -> some View {
        let on = ext.isOn()
        let name = ext.packIds.compactMap { ThemePack.pack(id: $0)?.displayName }.joined(separator: " & ")
        return SettingsToggleRow(
            icon: "paintpalette",
            title: LocalizedStringKey(name),
            isOn: on,
            action: { ThemeExtensions.setOn(ext, !on) }
        )
    }
}
