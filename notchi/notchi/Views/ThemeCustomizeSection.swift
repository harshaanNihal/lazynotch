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

    /// This pack as it would look with `overrides`, for the gallery card; never touches the live theme.
    func applying(_ overrides: ThemeOverrides) -> ThemePack {
        let theme = ResolvedTheme.resolve(pack: self, overrides: overrides)
        return ThemePack(
            id: id, displayName: displayName, palette: theme.palette, typography: theme.typography,
            avatar: theme.avatar, corners: theme.corners, motion: theme.motion, voice: theme.voice, glow: theme.glow,
            colorScheme: colorScheme
        )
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
    /// The overrides a hovered option would make; the gallery's selected card draws them. Never committed.
    @Binding var pending: ThemeOverrides?

    init(pending: Binding<ThemeOverrides?> = .constant(nil)) {
        _pending = pending
    }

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
                field: \.avatar, pending: $pending, name: { $0.label },
                leading: { style in
                    AnyView(GlowPet(mood: .working, size: 16, pack: pack.previewing(style, palette: live.palette), label: "A"))
                }
            )

            CustomizeRow(
                title: "Accent", defaultName: "Pack", options: AccentChoice.allCases,
                field: \.accent, pending: $pending, name: { $0.label },
                leading: { choice in AnyView(Circle().fill(choice.fill).frame(width: 10, height: 10)) }
            )

            CustomizeRow(
                title: "Font", defaultName: pack.fontLabel, options: ThemeFontDesign.allCases,
                field: \.fontDesign, pending: $pending, name: { $0.label }, design: { $0.fontDesign }
            )

            CustomizeRow(
                title: "Corners", defaultName: pack.corners.label, options: CornerStyle.allCases,
                field: \.corners, pending: $pending, name: { $0.label }
            )

            CustomizeRow(
                title: "Motion", defaultName: pack.motion.label, options: MotionStyle.allCases,
                field: \.motion, pending: $pending, name: { $0.label }, hint: "Still also follows Reduce Motion."
            )

            CustomizeRow(
                title: "Glow", defaultName: pack.glow.label, options: GlowStyle.allCases,
                field: \.glow, pending: $pending, name: { $0.label }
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
/// Hovering a segment previews it through `pending`; only a click writes `ThemeStore.overrides`.
private struct CustomizeRow<Option: Hashable>: View {
    let title: LocalizedStringKey
    let defaultName: String
    let options: [Option]
    let field: WritableKeyPath<ThemeOverrides, Option?>
    @Binding var pending: ThemeOverrides?
    let name: (Option) -> String
    var design: ((Option) -> Font.Design?)? = nil
    var hint: LocalizedStringKey? = nil
    var leading: ((Option) -> AnyView)? = nil

    var body: some View {
        let store = ThemeStore.shared
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
                .accessibilityAddTraits(.isHeader)
            SegmentedChoice(
                options: options,
                selection: Binding(get: { store.overrides[keyPath: field] }, set: { store.overrides[keyPath: field] = $0 }),
                name: name, defaultName: defaultName,
                title: title, hint: hint, design: design, leading: leading,
                onHover: { option, isInside in
                    let trial = ThemeCustomizeSection.trial(store.overrides, setting: field, to: option)
                    if isInside {
                        pending = trial
                    } else if pending == trial {
                        // Leaving one segment for the next can report the exit last; only clear our own preview.
                        pending = nil
                    }
                }
            )
        }
    }
}

extension ThemeCustomizeSection {
    /// The committed overrides with one field swapped for the hovered choice.
    static func trial<Option>(_ overrides: ThemeOverrides, setting field: WritableKeyPath<ThemeOverrides, Option?>, to option: Option?) -> ThemeOverrides {
        var trial = overrides
        trial[keyPath: field] = option
        return trial
    }
}
