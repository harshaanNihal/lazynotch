import SwiftUI

/// Settings › Appearance › Mascots: one switch, and a picker per agent with a live 22pt preview of each option.
struct MascotSettingsView: View {
    private var settings: MascotSettings { .shared }
    @State private var expanded: AgentProvider?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsToggleRow(
                icon: "face.smiling", title: "Agent mascots", isOn: settings.enabled,
                action: { settings.setEnabled(!settings.enabled) }
            )
            if settings.enabled {
                ForEach(AgentProvider.allCases, id: \.self) { provider in
                    VStack(alignment: .leading, spacing: 0) {
                        SettingsPickerHeader(
                            icon: "pawprint",
                            title: LocalizedStringKey(provider.displayName),
                            value: choiceName(for: provider),
                            isExpanded: expanded == provider
                        ) {
                            expanded = expanded == provider ? nil : provider
                        }
                        if expanded == provider { picker(for: provider) }
                    }
                }
            }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: expanded)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: settings.enabled)
    }

    private func choiceName(for provider: AgentProvider) -> String {
        settings.kind(for: provider)?.displayName ?? String(localized: "Theme creature")
    }

    private func picker(for provider: AgentProvider) -> some View {
        let current = settings.kind(for: provider)
        return SettingsPicker(rowCount: MascotKind.allCases.count + 1) {
            ForEach(MascotKind.allCases) { kind in
                option(name: kind.displayName, isSelected: current == kind, preview: MascotView(kind: kind, mood: .working, size: 22, color: NightPalette.glow, eye: NightPalette.ground)) {
                    settings.setChoice(kind, for: provider)
                }
            }
            option(name: String(localized: "Theme creature"), isSelected: current == nil, preview: GlowPet(mood: .working, size: 22)) {
                settings.setChoice(nil, for: provider)
            }
        }
    }

    private func option(name: String, isSelected: Bool, preview: some View, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Circle()
                    .fill(isSelected ? NightPalette.glowInk : Color.clear)
                    .frame(width: 6, height: 6)
                preview
                    .frame(width: 30, height: 26, alignment: .bottom)
                    .accessibilityHidden(true)
                Text(name)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(isSelected ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, SettingsLayout.pickerOptionHorizontalPadding)
            .padding(.vertical, 2)
            .background(isSelected ? TerminalColors.hoverBackground : Color.clear)
            .cornerRadius(themedRadius(4))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
