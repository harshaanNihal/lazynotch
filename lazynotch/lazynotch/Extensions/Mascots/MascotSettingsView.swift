import SwiftUI

/// The Mascots extension's settings: a picker per agent with a live 22pt preview of each option.
struct MascotSettingsView: View {
    private var settings: MascotSettings { .shared }
    @State private var expanded: MascotSlot?
    @State private var accessoryExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            SettingsToggleRow(
                icon: "menubar.rectangle", title: "Use in the notch",
                hint: "Shows mascots in the closed notch too. Off keeps the theme's creature there, whose mood reads at a glance.", isOn: settings.inNotch,
                action: { settings.setInNotch(!settings.inNotch) }
            )
            ForEach(MascotSlot.allCases, id: \.self) { slot in
                VStack(alignment: .leading, spacing: 0) {
                    SettingsPickerHeader(
                        icon: "pawprint",
                        leading: preview(for: settings.choice(for: slot), size: 15),
                        title: LocalizedStringKey(slot.displayName),
                        value: choiceName(for: slot),
                        isExpanded: expanded == slot
                    ) {
                        expanded = expanded == slot ? nil : slot
                    }
                    if expanded == slot { picker(for: slot) }
                }
            }
            if let face = settings.chosenFace { accessoryPicker(wornBy: face) }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: expanded)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: accessoryExpanded)
    }

    private func accessoryPicker(wornBy face: MascotKind) -> some View {
        let options: [MascotAccessory?] = [nil] + MascotAccessory.allCases
        return VStack(alignment: .leading, spacing: 0) {
            SettingsPickerHeader(
                icon: "crown", title: "Accessory",
                value: settings.accessory?.displayName ?? String(localized: "None"),
                isExpanded: accessoryExpanded
            ) {
                accessoryExpanded.toggle()
            }
            if accessoryExpanded {
                SettingsPicker(rowCount: options.count) {
                    ForEach(options, id: \.self) { accessory in
                        option(
                            name: accessory?.displayName ?? String(localized: "None"),
                            isSelected: settings.accessory == accessory,
                            preview: MascotView(kind: face, mood: .working, size: 15, color: NightPalette.glowInk, eye: NightPalette.ground, accessory: accessory)
                        ) {
                            settings.setAccessory(accessory)
                        }
                    }
                }
            }
        }
    }

    /// The slot's current creature, shown in the icon column in place of a pawprint every row shares.
    private func preview(for choice: MascotChoice, size: CGFloat) -> AnyView {
        switch choice {
        case .mascot(let kind): AnyView(MascotView(kind: kind, mood: .working, size: size, color: NightPalette.glowInk, eye: NightPalette.ground))
        case .avatar(let style): AnyView(GlowPet(mood: .working, size: size, theme: ThemeStore.shared.resolved.withAvatar(style), label: "A"))
        case .theme: AnyView(GlowPet(mood: .working, size: size))
        }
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
                option(name: kind.displayName, isSelected: current == .mascot(kind), preview: MascotView(kind: kind, mood: .working, size: 22, color: NightPalette.glowInk, eye: NightPalette.ground)) {
                    settings.setChoice(.mascot(kind), for: slot)
                }
            }
            Text("Theme avatars")
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
                .padding(.horizontal, SettingsLayout.pickerOptionHorizontalPadding)
                .padding(.top, 4)
            ForEach(AvatarStyle.allCases, id: \.self) { style in
                option(name: style.label, isSelected: current == .avatar(style), preview: GlowPet(mood: .working, size: 22, theme: ThemeStore.shared.resolved.withAvatar(style), label: "A")) {
                    settings.setChoice(.avatar(style), for: slot)
                }
            }
            option(name: String(localized: "Theme creature"), isSelected: current == .theme, preview: GlowPet(mood: .working, size: 22)) {
                settings.setChoice(.theme, for: slot)
            }
        }
    }

    private func option(name: String, isSelected: Bool, preview: some View, action: @escaping () -> Void) -> some View {
        SettingsPickerOption(
            title: name, isSelected: isSelected,
            leading: AnyView(preview.frame(width: 22, height: 22, alignment: .bottom).accessibilityHidden(true)),
            action: action
        )
    }
}
