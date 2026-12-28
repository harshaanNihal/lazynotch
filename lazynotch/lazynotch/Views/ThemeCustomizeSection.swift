import SwiftUI

struct ThemeCustomizeSection: View {
    @Binding var path: [SettingsScreen]
    /// The overrides a hovered option would make; the gallery's selected card and the pinned strip draw them. Never committed.
    @Binding var pending: ThemeOverrides?

    var body: some View {
        let store = ThemeStore.shared
        let pack = store.currentPack
        let live = store.resolved
        let avatarOptions = AvatarStyle.allCases.filter { pack.creatureLabel != nil || $0 != pack.avatar }

        let mascotsOn = MascotSettings.shared.showsMascots
        let mascotsName = Extensions.feature(.mascots)?.name ?? String(localized: "Mascots")

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Customize")
                    .panelKicker()
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if !store.overrides.isEmpty {
                    if let saved = ThemeMixStore.shared.mix(pack: pack, overrides: store.overrides) {
                        Text("Saved as \(saved.name)")
                            .panelFont(size: 10)
                            .foregroundColor(TerminalColors.dimmedText)
                    } else {
                        PanelTextAction(title: "Save as theme", role: .quiet, size: .small) {
                            ThemeMixStore.shared.save(pack: pack, overrides: store.overrides)
                        }
                    }
                    PanelTextAction(title: "Reset to \(pack.displayName) defaults", role: .quiet, size: .small) {
                        store.overrides = ThemeOverrides()
                    }
                }
            }

            CustomizeRow(
                title: "Avatar", defaultName: pack.creatureLabel ?? pack.avatar.label, options: avatarOptions,
                field: \.avatar, pending: $pending, name: { $0.label },
                hint: mascotsOn ? "Agent mascots are on, so live sessions show mascots." : nil,
                dimmed: mascotsOn,
                dimmedAction: mascotsOn ? (
                    title: String(localized: "\(mascotsName) settings"),
                    action: { path.append(.extension(.mascots)) }
                ) : nil,
                leading: { style in
                    AnyView(GlowPet(mood: .working, size: 16, theme: live.withAvatar(style), label: "A"))
                },
                defaultLeading: {
                    // The pack's own creature or avatar, in the live colours, so Default is drawn like the styles beside it.
                    var own = live.withAvatar(pack.avatar)
                    own.creature = pack.creature
                    own.mascot = pack.mascot
                    return AnyView(GlowPet(mood: .working, size: 16, theme: own, label: "A"))
                }()
            )

            CustomizeRow(
                title: "Accent", defaultName: pack.accentLabel, options: AccentChoice.allCases.filter { $0 != pack.accentChoice },
                field: \.accentPick, pending: $pending, name: { $0.label },
                hint: store.overrides.hasCustomAlive ? "Custom colour set under Colours" : "Creatures, meters and the notch ring.",
                noSelection: store.overrides.hasCustomAlive,
                leading: { choice in AnyView(Self.accentSwatch(choice.fill, ring: live.palette.avatarRing)) },
                defaultLeading: AnyView(Self.accentSwatch(pack.palette.aliveFill, ring: live.palette.avatarRing))
            )

            CustomizeRow(
                title: "Font", defaultName: pack.fontLabel,
                options: ThemeFontDesign.allCases.filter { pack.typography.customFamily != nil || $0.fontDesign != pack.typography.design },
                field: \.fontDesign, pending: $pending, name: { $0.label }, design: { $0.fontDesign },
                hint: "Body text, kickers and headlines."
            )

            if pack.layout == .moment {
                CustomizeRow(
                    title: "Look", defaultName: PanelLook.soft.label, options: PanelLook.allCases.filter { $0 != .soft },
                    field: \.look, pending: $pending, name: { $0.label },
                    hint: "How round and how tight the cards are."
                )
            }

            CustomizeRow(
                title: "Corners", defaultName: pack.corners.label, options: CornerStyle.allCases.filter { $0 != pack.corners },
                field: \.corners, pending: $pending, name: { $0.label },
                hint: "Wells, cards and monogram tiles."
            )

            CustomizeRow(
                title: "Motion", defaultName: pack.motion.label, options: MotionStyle.allCases.filter { $0 != pack.motion },
                field: \.motion, pending: $pending, name: { $0.label },
                hint: "Reduce Motion in System Settings always holds everything still."
            )

            CustomizeRow(
                title: "Glow", defaultName: pack.glow.label, options: GlowStyle.allCases.filter { $0 != pack.glow },
                field: \.glow, pending: $pending, name: { $0.label }
            )

            ThemeColoursSection(pending: $pending)
        }
    }

    private static func accentSwatch(_ fill: Color, ring: Color?) -> some View {
        Circle().fill(fill).frame(width: 10, height: 10)
            .overlay { if let ring { Circle().strokeBorder(ring, lineWidth: 1) } }
    }
}

/// A customize row: a dimmed title over a `SegmentedChoice` whose leading segment is "Default (pack)".
/// Hovering a segment previews it through `pending`; only a click writes `ThemeStore.overrides`.
/// The pack's own value is the Default segment, so it is not offered a second time as an option.
struct CustomizeRow<Option: Hashable>: View {
    let title: LocalizedStringKey
    let defaultName: String
    let options: [Option]
    let field: WritableKeyPath<ThemeOverrides, Option?>
    @Binding var pending: ThemeOverrides?
    let name: (Option) -> String
    var design: ((Option) -> Font.Design?)? = nil
    var hint: LocalizedStringKey? = nil
    var noSelection = false
    var dimmed = false
    var dimmedAction: (title: String, action: () -> Void)? = nil
    var leading: ((Option) -> AnyView)? = nil
    var defaultLeading: AnyView? = nil
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let store = ThemeStore.shared
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
            if dimmed, hint != nil || dimmedAction != nil {
                VStack(alignment: .leading, spacing: 0) {
                    if let hint {
                        Text(hint)
                            .panelFont(size: 10)
                            .foregroundColor(TerminalColors.dimmedText)
                    }
                    if let dimmedAction {
                        PanelTextAction(
                            title: LocalizedStringKey(dimmedAction.title), role: .quiet, size: .tiny,
                            accessibilityLabel: dimmedAction.title,
                            trailing: { Image(systemName: "chevron.right").panelIcon(size: 8, weight: .semibold) },
                            action: dimmedAction.action
                        )
                        .frame(minHeight: 24 * panelScale, alignment: .leading)
                    }
                }
            }
            SegmentedChoice(
                options: options,
                selection: Binding(get: { store.overrides[keyPath: field] }, set: { store.overrides[keyPath: field] = $0 }),
                name: name, defaultName: defaultName,
                title: title, hint: dimmed ? nil : hint, design: design, leading: leading,
                defaultLeading: defaultLeading, noSelection: noSelection,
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
            .opacity(dimmed ? 0.5 : 1)
        }
    }
}

private extension MascotSettings {
    /// True while some creature slot draws a mascot, which hides the theme's Avatar on live surfaces.
    var showsMascots: Bool {
        MascotSlot.allCases.contains { if case .mascot = choice(for: $0) { true } else { false } }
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
