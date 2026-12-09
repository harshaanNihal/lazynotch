import SwiftUI

/// Settings › Appearance › Mascots: one switch, and a picker per agent with a live 22pt preview of each option.
struct MascotSettingsView: View {
    private var settings: MascotSettings { .shared }
    @State private var expanded: MascotSlot?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsToggleRow(
                icon: "face.smiling", title: "Agent mascots", isOn: settings.enabled,
                action: { settings.setEnabled(!settings.enabled) }
            )
            if settings.enabled {
                ForEach(MascotSlot.allCases, id: \.self) { slot in
                    VStack(alignment: .leading, spacing: 0) {
                        SettingsPickerHeader(
                            icon: "pawprint",
                            title: LocalizedStringKey(slot.displayName),
                            value: choiceName(for: slot),
                            isExpanded: expanded == slot
                        ) {
                            expanded = expanded == slot ? nil : slot
                        }
                        if expanded == slot { picker(for: slot) }
                    }
                }
            }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: expanded)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: settings.enabled)
    }

    private func choiceName(for slot: MascotSlot) -> String {
        switch settings.choice(for: slot) {
        case .mascot(let kind): kind.displayName
        case .avatar(let style): style.label
        case .theme: String(localized: "Theme creature")
        }
    }

    private func picker(for slot: MascotSlot) -> some View {
        let current = settings.choice(for: slot)
        return SettingsPicker(rowCount: MascotKind.allCases.count + AvatarStyle.allCases.count + 2) {
            ForEach(MascotKind.allCases) { kind in
                option(name: kind.displayName, isSelected: current == .mascot(kind), preview: MascotView(kind: kind, mood: .working, size: 22, color: NightPalette.glow, eye: NightPalette.ground)) {
                    settings.setChoice(.mascot(kind), for: slot)
                }
            }
            Text("Theme avatars")
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
                .padding(.horizontal, SettingsLayout.pickerOptionHorizontalPadding)
                .padding(.top, 4)
            ForEach(AvatarStyle.allCases, id: \.self) { style in
                option(name: style.label, isSelected: current == .avatar(style), preview: GlowPet(mood: .working, size: 22, pack: ThemeStore.shared.currentPack.previewing(style, palette: ThemeStore.shared.resolved.palette), label: "A")) {
                    settings.setChoice(.avatar(style), for: slot)
                }
            }
            option(name: String(localized: "Theme creature"), isSelected: current == .theme, preview: GlowPet(mood: .working, size: 22)) {
                settings.setChoice(.theme, for: slot)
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
