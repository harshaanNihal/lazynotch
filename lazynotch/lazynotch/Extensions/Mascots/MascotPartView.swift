import SwiftUI

/// Theme › Mix your own › Mascots: one creature for everyone or one for each agent, and what faces wear.
struct MascotPartView: View {
    /// nil is everyone.
    @State private var slot: MascotSlot?
    @Environment(\.panelScale) private var panelScale

    private var settings: MascotSettings { .shared }
    private var theme: ResolvedTheme { ThemeStore.shared.resolved }

    var body: some View {
        VStack(alignment: .leading, spacing: 10 * panelScale) {
            HStack(alignment: .top, spacing: 4 * panelScale) {
                who(nil, name: String(localized: "Everyone")) {
                    Image(systemName: "person.2.fill").panelIcon(size: 13).foregroundColor(TerminalColors.secondaryText)
                }
                ForEach(MascotSlot.allCases) { slot in
                    who(slot, name: slot.displayName) { pet(settings.applied(to: theme, slot: slot), size: 16) }
                }
            }

            PartGrid(columns: 5) {
                option(.theme, name: String(localized: "Theme's own"), theme: theme)
                if slot == nil {
                    PartCell(label: String(localized: "Each its own"), isSelected: settings.isEachItsOwn, height: 40, action: settings.pickEachItsOwn) {
                        HStack(spacing: 1) {
                            ForEach([MascotKind.claude, .codex]) { pet(with($0), size: 13) }
                        }
                    }
                }
                ForEach(MascotKind.allCases) { option(.mascot($0), name: $0.displayName, theme: with($0)) }
            }

            heading("Simple shapes")
            PartGrid(columns: 5) {
                ForEach(AvatarStyle.allCases, id: \.self) { option(.avatar($0), name: $0.label, theme: theme.withAvatar($0)) }
            }

            if let face = settings.chosenFace {
                heading("Hats and glasses")
                PartGrid(columns: 5) {
                    ForEach([nil] + MascotAccessory.allCases, id: \.self) { item in
                        PartCell(label: item?.displayName ?? String(localized: "None"), isSelected: settings.accessory == item, height: 40) {
                            settings.setAccessory(item)
                        } picture: {
                            MascotView(kind: face, mood: .working, size: 18, accessory: item).padding(.top, 8)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 2) {
                SettingsToggleRow(
                    icon: "menubar.rectangle", title: "Show them in the closed notch",
                    hint: "Off keeps the theme's creature there.", isOn: settings.inNotch,
                    action: { settings.setInNotch(!settings.inNotch) }
                )
                SettingsToggleRow(
                    icon: "pin", title: "Keep them when I pick another preset", isOn: settings.keepsOnPreset,
                    action: { settings.keepsOnPreset.toggle() }
                )
            }
        }
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title).panelFont(size: 11, weight: .semibold).foregroundColor(TerminalColors.secondaryText).accessibilityAddTraits(.isHeader)
    }

    private func with(_ kind: MascotKind) -> ResolvedTheme {
        var theme = theme
        theme.creature = nil
        theme.mascot = kind
        return theme
    }

    private func pet(_ theme: ResolvedTheme, size: CGFloat) -> some View {
        GlowPet(mood: .working, size: size * panelScale, onBand: true, theme: theme, label: "A").accessibilityHidden(true)
    }

    private func option(_ choice: MascotChoice, name: String, theme: ResolvedTheme) -> some View {
        let isSelected = slot.map { settings.choice(for: $0) == choice } ?? (settings.everyone == choice)
        return PartCell(label: name, isSelected: isSelected, height: 40) {
            if let slot { settings.pick(choice, for: slot) } else { settings.pickForEveryone(choice) }
        } picture: {
            pet(theme, size: 18)
        }
    }

    private func who(_ value: MascotSlot?, name: String, @ViewBuilder picture: () -> some View) -> some View {
        PartTab(title: name, isSelected: slot == value, action: { slot = value }, picture: picture)
    }
}
