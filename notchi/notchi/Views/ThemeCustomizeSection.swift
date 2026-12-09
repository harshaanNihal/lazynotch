import SwiftUI

/// Display names for the customize choices. Voice is deliberately absent from the section:
/// no view reads `ThemeStore.resolved.voice` yet, so a control would do nothing.
extension AvatarStyle {
    var label: String {
        switch self {
        case .glow: String(localized: "Glow")
        case .orb: String(localized: "Orb")
        case .monogram: String(localized: "Monogram")
        case .dot: String(localized: "Dot")
        case .sunDisc: String(localized: "Sun disc")
        }
    }
}
extension ThemeFontDesign {
    var label: String {
        switch self {
        case .rounded: String(localized: "Rounded")
        case .system: String(localized: "System")
        case .serif: String(localized: "Serif")
        case .monospaced: String(localized: "Mono")
        }
    }
}
extension CornerStyle {
    var label: String {
        switch self {
        case .round: String(localized: "Round")
        case .soft: String(localized: "Soft")
        case .square: String(localized: "Square")
        }
    }
}
extension MotionStyle {
    var label: String {
        switch self {
        case .lively: String(localized: "Lively")
        case .calm: String(localized: "Calm")
        case .still: String(localized: "Still")
        }
    }
}
extension GlowStyle {
    var label: String {
        switch self {
        case .off: String(localized: "Off")
        case .soft: String(localized: "Soft")
        case .bright: String(localized: "Bright")
        }
    }
}
extension AccentChoice {
    var label: String {
        switch self {
        case .lime: String(localized: "Lime")
        case .mint: String(localized: "Mint")
        case .glacier: String(localized: "Glacier")
        case .lilac: String(localized: "Lilac")
        case .orchid: String(localized: "Orchid")
        }
    }
}

extension ThemePack {
    /// The font choice this pack's typography corresponds to, for the "Default (...)" hint.
    var fontLabel: String {
        if let family = typography.customFamily { return family }
        return ThemeFontDesign.allCases.first { $0.fontDesign == typography.design }?.label ?? String(localized: "System")
    }

    /// A copy that draws with `style`, so GlowPet can preview an avatar without touching the live theme.
    func previewing(_ style: AvatarStyle, palette: ThemePalette) -> ThemePack {
        ThemePack(
            id: id, displayName: displayName, palette: palette, typography: typography,
            avatar: style, corners: corners, motion: motion, voice: voice, glow: glow,
            colorScheme: colorScheme
        )
    }
}

struct ThemeCustomizeSection: View {
    var body: some View {
        let store = ThemeStore.shared
        let pack = store.currentPack
        let live = store.resolved

        VStack(alignment: .leading, spacing: 8) {
            Text("Customize")
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.secondaryText)
                .accessibilityAddTraits(.isHeader)

            CustomizeRow(
                title: "Avatar", defaultName: pack.avatar.label, options: AvatarStyle.allCases,
                selection: Binding(get: { store.overrides.avatar }, set: { store.overrides.avatar = $0 }),
                name: { $0.label }
            ) { style in
                AnyView(GlowPet(mood: .working, size: 16, pack: pack.previewing(style, palette: live.palette), label: "A"))
            }

            CustomizeRow(
                title: "Accent", defaultName: "Pack", options: AccentChoice.allCases,
                selection: Binding(get: { store.overrides.accent }, set: { store.overrides.accent = $0 }),
                name: { $0.label }
            ) { choice in
                AnyView(Circle().fill(choice.fill).frame(width: 10, height: 10))
            }

            CustomizeRow(
                title: "Font", defaultName: pack.fontLabel, options: ThemeFontDesign.allCases,
                selection: Binding(get: { store.overrides.fontDesign }, set: { store.overrides.fontDesign = $0 }),
                name: { $0.label }, design: { $0.fontDesign }
            )

            CustomizeRow(
                title: "Corners", defaultName: pack.corners.label, options: CornerStyle.allCases,
                selection: Binding(get: { store.overrides.corners }, set: { store.overrides.corners = $0 }),
                name: { $0.label }
            )

            CustomizeRow(
                title: "Motion", defaultName: pack.motion.label, options: MotionStyle.allCases,
                selection: Binding(get: { store.overrides.motion }, set: { store.overrides.motion = $0 }),
                name: { $0.label }, hint: "Still also follows Reduce Motion."
            )

            CustomizeRow(
                title: "Glow", defaultName: pack.glow.label, options: GlowStyle.allCases,
                selection: Binding(get: { store.overrides.glow }, set: { store.overrides.glow = $0 }),
                name: { $0.label }
            )

            ThemeColorsSection()

            if !store.overrides.isEmpty {
                Button("Reset to \(pack.displayName) defaults") {
                    store.overrides = ThemeOverrides()
                }
                .buttonStyle(PressableButtonStyle())
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)
            }
        }
    }
}

/// A customize row: a dimmed title over a `SegmentedChoice` whose leading segment is "Default (pack)".
private struct CustomizeRow<Option: Hashable>: View {
    let title: LocalizedStringKey
    let defaultName: String
    let options: [Option]
    let selection: Binding<Option?>
    let name: (Option) -> String
    var design: ((Option) -> Font.Design?)? = nil
    var hint: LocalizedStringKey? = nil
    var leading: ((Option) -> AnyView)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
                .accessibilityAddTraits(.isHeader)
            SegmentedChoice(
                options: options, selection: selection, name: name, defaultName: defaultName,
                title: title, hint: hint, design: design, leading: leading
            )
        }
    }
}
