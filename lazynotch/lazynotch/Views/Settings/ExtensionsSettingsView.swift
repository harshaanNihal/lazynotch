import SwiftUI

/// Every feature beyond Fleet and every extra theme, each with one switch.
struct ExtensionsSettingsView: View {
    @Binding var path: [SettingsScreen]
    /// Bumped on any defaults change, so the rows follow a switch flipped elsewhere (Setup, Privacy).
    @State private var revision = 0
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let _ = revision
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            ExtensionPresetBar()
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

    private func featureRow(_ feature: FeatureExtension) -> some View {
        let on = feature.id.isOn()
        let blocked = !on && !feature.isAvailable()
        return VStack(alignment: .leading, spacing: 2) {
            SettingsToggleRow(
                icon: feature.symbol,
                title: LocalizedStringKey(feature.name),
                hint: LocalizedStringKey(blocked ? feature.requirement ?? feature.summary : (on ? feature.offWarning() : nil) ?? feature.summary),
                isOn: on,
                action: { Extensions.set(feature.id, on: !on) }
            )
            .disabled(blocked)
            if on || feature.settingsWhenOff, let screen = feature.settings {
                let label = String(localized: "\(feature.name) settings")
                PanelTextAction(
                    title: LocalizedStringKey(label), role: .quiet, size: .small, accessibilityLabel: label,
                    trailing: { Image(systemName: "chevron.right").panelIcon(size: 8, weight: .semibold) },
                    action: { path.append(screen) }
                )
                .frame(minHeight: 24 * panelScale, alignment: .leading)
                .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
            }
        }
    }

    private func themeRow(_ ext: ThemeExtension) -> some View {
        let on = ext.isOn()
        let name = ext.packIds.compactMap { ThemePack.pack(id: $0)?.displayName }.joined(separator: " & ")
        return VStack(alignment: .leading, spacing: 2) {
            SettingsToggleRow(
                icon: "paintpalette",
                title: LocalizedStringKey(name),
                hint: ext.inspiration.map { "Inspired by \($0.lastPathComponent). Not affiliated with it." },
                isOn: on,
                action: { ThemeExtensions.setOn(ext, !on) }
            )
            if let project = ext.inspiration {
                PanelTextAction(
                    title: "Open the project", role: .quiet, size: .small,
                    accessibilityLabel: String(localized: "Open \(project.lastPathComponent) on GitHub"),
                    action: { NSWorkspace.shared.open(project) }
                )
                .frame(minHeight: 24 * panelScale, alignment: .leading)
                .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
            }
        }
    }
}
