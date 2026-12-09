import SwiftUI

/// Display names for the customize choices. Voice is deliberately absent from the section:
/// no view reads `ThemeStore.resolved.voice` yet, so a control would do nothing.
extension AvatarStyle {
    var label: String { self == .sunDisc ? "Sun disc" : rawValue.capitalized }
}
extension ThemeFontDesign {
    var label: String {
        switch self {
        case .rounded: "Rounded"
        case .system: "System"
        case .serif: "Serif"
        case .monospaced: "Mono"
        }
    }
}
extension CornerStyle { var label: String { rawValue.capitalized } }
extension MotionStyle { var label: String { rawValue.capitalized } }
extension GlowStyle { var label: String { rawValue.capitalized } }
extension AccentChoice { var label: String { rawValue.capitalized } }

extension ThemePack {
    /// The font choice this pack's typography corresponds to, for the "Default (...)" hint.
    var fontLabel: String {
        if let family = typography.customFamily { return family }
        return ThemeFontDesign.allCases.first { $0.fontDesign == typography.design }?.label ?? "System"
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
            SegmentedChoice(
                options: options, selection: selection, name: name, defaultName: defaultName,
                hint: hint, design: design, leading: leading
            )
        }
    }
}
