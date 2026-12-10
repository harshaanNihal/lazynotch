import SwiftUI

struct ThemeCustomizeSection: View {
    /// The overrides a hovered option would make; the gallery's selected card draws them. Never committed.
    @Binding var pending: ThemeOverrides?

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
                    AnyView(GlowPet(mood: .working, size: 16, theme: live.withAvatar(style), label: "A"))
                }
            )

            CustomizeRow(
                title: "Accent", defaultName: String(localized: "Pack"), options: AccentChoice.allCases,
                field: \.accent, pending: $pending, name: { $0.label },
                leading: { choice in
                    AnyView(
                        Circle().fill(choice.fill).frame(width: 10, height: 10)
                            .overlay { if let ring = live.palette.avatarRing { Circle().strokeBorder(ring, lineWidth: 1) } }
                    )
                }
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

            ThemeColoursSection()

            ChartColoursSection()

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
        VStack(alignment: .leading, spacing: 4) {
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
