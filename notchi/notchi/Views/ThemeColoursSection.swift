import SwiftUI

extension ThemeColourRole {
    /// A small curated set per role, led by the pack's own roles and filled out with shared extras on the pack's
    /// light or dark side; the full picker covers everything else. Status roles never offer amber (it belongs to
    /// Needs you), and text presets are tinted inks, never white or neutral grey. A preset that would raise a
    /// warning on its own row (a status clash, an unreadable ink or ground) is left out, so no curated pick warns.
    func presets(in pack: ThemePack) -> [String] {
        let p = pack.palette
        let own: [Color] = switch self {
        case .alive, .resting, .asleep, .failed: [p.aliveFill, p.fault]
        case .needsYou: []
        case .ground: [p.ground, p.well]
        case .well: [p.well, p.ground]
        case .textPrimary: [p.inkPrimary, p.inkSecondary]
        case .textSecondary: [p.inkSecondary, p.inkDimText]
        case .textDim: [p.inkDimText, p.inkSecondary]
        case .promptBubble: [p.promptBubbleFill, p.well]
        }
        var seen: Set<String> = [color(in: p).hexString]
        var out: [String] = []
        for hex in own.map(\.hexString) + sharedPresets(isLight: pack.colorScheme == .light)
        where seen.insert(hex).inserted && !ThemePalette.isReserved(hex: hex, for: self, in: pack) && !warns(hex, in: pack) {
            out.append(hex)
        }
        // A row the filter thinned below three is topped up from the pack's own quiet tones, filtered the same way.
        let quiet = [p.inkDim, p.slateDeep, p.inkSecondary]
        for tone in (isStatus ? quiet : quiet + [p.inkPrimary, p.inkDimText]) where out.count < 3 {
            let hex = tone.hexString
            if seen.insert(hex).inserted && !ThemePalette.isReserved(hex: hex, for: self, in: pack) && !warns(hex, in: pack) {
                out.append(hex)
            }
        }
        // A status row the filter emptied (every pastel sits too close to a light alive fill) gets slightly darker steps of the
        // pack's own fault and alive colours, which keep their hue and still pass the same checks.
        if out.isEmpty, isStatus {
            let black = Color(red: 0, green: 0, blue: 0)
            for (tone, _) in darkerBase(p) {
                for t in Self.darkerSteps {
                    let hex = ThemePalette.mix(tone, black, t).hexString
                    if seen.insert(hex).inserted && !ThemePalette.isReserved(hex: hex, for: self, in: pack) && !warns(hex, in: pack) {
                        out.append(hex)
                    }
                }
            }
        }
        return Array(out.prefix(9))
    }

    private static let darkerSteps = [0.04, 0.08, 0.12]

    private func darkerBase(_ p: ThemePalette) -> [(Color, String)] {
        [(p.fault, String(localized: "failed")), (p.aliveFill, String(localized: "alive"))]
    }

    private func warns(_ hex: String, in pack: ThemePack) -> Bool {
        guard Self.editable.contains(self) else { return false }
        var o = ThemeOverrides()
        o.setColour(self, hex)
        return !(ThemePalette.warnings(overrides: o, pack: pack)[self] ?? []).isEmpty
    }

    private func sharedPresets(isLight: Bool) -> [String] {
        switch self {
        case .alive, .resting, .asleep, .failed:
            ["#e9f7a1", "#9df2c6", "#8fbeff", "#d8b8ff", "#f5b0ec", "#ff6b6b", "#9ea6c7"]
        case .needsYou: ["#ffb454", "#ffc66b", "#ff9f43"]
        case .ground: isLight ? ["#f6f1e7", "#ffffff", "#eef1fa"] : ["#0a0d1a", "#111111", "#1b1b1f", "#0f1b14"]
        case .well: isLight ? ["#e8e2d4", "#e4e4ea", "#dfe4f2"] : ["#161c36", "#222222", "#2a2a30", "#1c2a22"]
        case .textPrimary: isLight ? ["#121a30", "#101828"] : ["#e6e8f2", "#f3efe4", "#fff6e6"]
        case .textSecondary: isLight ? ["#465070", "#4a5568"] : ["#9ea6c7", "#b4c2ab"]
        case .textDim: isLight ? ["#5a6481", "#5b6173"] : ["#7e84a5", "#95a48b"]
        case .promptBubble: ["#0062cc", "#5e5ce6", "#248a3d", "#6b6b70"]
        }
    }

    /// What a preset swatch is called, for VoiceOver and the hover tooltip: a shared name, else the pack role it came from.
    func presetName(_ hex: String, in pack: ThemePack) -> String {
        if let name = Self.sharedPresetNames[hex.lowercased()] { return name }
        let p = pack.palette
        let ownRoles: [(Color, String)] = [
            (p.ground, String(localized: "ground")), (p.well, String(localized: "well")),
            (p.inkPrimary, String(localized: "primary text")), (p.inkSecondary, String(localized: "secondary text")),
            (p.inkDimText, String(localized: "dim text")), (p.aliveFill, String(localized: "alive")),
            (p.fault, String(localized: "failed")),
            (p.inkDim, String(localized: "resting")), (p.slateDeep, String(localized: "asleep")), (p.promptBubbleFill, String(localized: "prompt bubble")),
        ]
        if let match = ownRoles.first(where: { $0.0.hexString == hex.lowercased() }) { return "\(pack.displayName) \(match.1)" }
        let black = Color(red: 0, green: 0, blue: 0)
        for (tone, name) in darkerBase(p) where Self.darkerSteps.contains(where: { ThemePalette.mix(tone, black, $0).hexString == hex.lowercased() }) {
            return "\(pack.displayName) \(name), \(String(localized: "darker"))"
        }
        return hex
    }

    static func sharedPresetName(_ hex: String) -> String { sharedPresetNames[hex.lowercased()] ?? hex }

    private static let sharedPresetNames: [String: String] = [
        "#e9f7a1": String(localized: "Lime"), "#9df2c6": String(localized: "Mint"), "#8fbeff": String(localized: "Glacier"),
        "#d8b8ff": String(localized: "Lilac"), "#f5b0ec": String(localized: "Orchid"), "#ff6b6b": String(localized: "Coral"),
        "#9ea6c7": String(localized: "Mist"),
        "#ffb454": String(localized: "Amber"), "#ffc66b": String(localized: "Honey"), "#ff9f43": String(localized: "Tangerine"),
        "#0a0d1a": String(localized: "Navy"), "#111111": String(localized: "Graphite"), "#1b1b1f": String(localized: "Slate"),
        "#0f1b14": String(localized: "Moss"), "#f6f1e7": String(localized: "Linen"), "#ffffff": String(localized: "White"),
        "#eef1fa": String(localized: "Frost"),
        "#161c36": String(localized: "Navy"), "#222222": String(localized: "Graphite"), "#2a2a30": String(localized: "Slate"),
        "#1c2a22": String(localized: "Moss"), "#e8e2d4": String(localized: "Sand"), "#e4e4ea": String(localized: "Fog"),
        "#dfe4f2": String(localized: "Ice"),
        "#e6e8f2": String(localized: "Moon"), "#f3efe4": String(localized: "Cream"), "#fff6e6": String(localized: "Ivory"),
        "#121a30": String(localized: "Midnight"), "#101828": String(localized: "Ink"),
        "#b4c2ab": String(localized: "Sage"), "#465070": String(localized: "Dusk"), "#4a5568": String(localized: "Steel"),
        "#7e84a5": String(localized: "Haze"), "#95a48b": String(localized: "Lichen"), "#5a6481": String(localized: "Pewter"),
        "#5b6173": String(localized: "Stone"),
        "#0062cc": String(localized: "Blue"), "#5e5ce6": String(localized: "Indigo"), "#248a3d": String(localized: "Green"),
        "#6b6b70": String(localized: "Grey"),
        "#c3c9e6": String(localized: "Moon"), "#55c2d1": String(localized: "Teal"), "#d97857": String(localized: "Claude orange"),
        "#6670f1": String(localized: "Codex blue"), "#f5cc42": String(localized: "Devin yellow"), "#4fc3d7": String(localized: "Antigravity teal"),
    ]
}

extension ThemeColourWarning {
    func message(for role: ThemeColourRole) -> String {
        switch self {
        case .lowContrast: String(localized: "Low contrast: text should reach 4.5:1 on the background.")
        case .hueClash(let other):
            String(localized: "Close to \(other.shortName). \(role.shortName) and \(other.shortName) may look the same.")
        case .bandHidden: String(localized: "Hard to see on the notch band, which always stays black.")
        case .reservedForNeedsYou: String(localized: "Reserved for Needs you")
        }
    }
}

/// One row per colour role: the pack's default, curated presets and a full colour picker. Choosing Default clears the override.
/// Colours stays collapsed behind a quiet text action, like every other Customize row's title over its control.
struct ThemeColoursSection: View {
    /// A hovered swatch previews on the gallery card and the pinned strip, like a hovered segment does.
    @Binding var pending: ThemeOverrides?
    @State private var isExpanded = !(ThemeStore.shared.overrides.colours?.isEmpty ?? true)
    /// The role whose last pick was refused for sitting on amber.
    @State private var rejected: ThemeColourRole?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let store = ThemeStore.shared
        let pack = store.currentPack
        let hasOverrides = !(store.overrides.colours?.isEmpty ?? true)
        let warnings = isExpanded ? ThemePalette.warnings(overrides: store.overrides, pack: pack) : [:]

        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text("Colours")
                    .accessibilityAddTraits(.isHeader)
                if hasOverrides { Text("Custom") }
            }
            .panelFont(size: 10, weight: .medium)
            .foregroundColor(TerminalColors.dimmedText)

            PanelTextAction(title: isExpanded ? "Hide colours" : "Show colours", role: .quiet, size: .small) {
                isExpanded.toggle()
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(ThemeColourRole.editable, id: \.self) { role in
                        let presets = role.presets(in: pack)
                        ColourRoleRow(
                            title: role.title,
                            presets: presets,
                            packDefault: role.color(in: pack.palette),
                            hex: Binding(
                                get: { store.overrides.colours?[role.rawValue] },
                                set: { new in
                                    if let new, ThemePalette.isReserved(hex: new, for: role, in: pack) {
                                        rejected = role
                                        return
                                    }
                                    rejected = nil
                                    var overrides = store.overrides
                                    overrides.setColour(role, new)
                                    store.overrides = overrides
                                }
                            ),
                            warnings: (warnings[role] ?? []).map { $0.message(for: role) }
                                + (rejected == role ? [ThemeColourWarning.reservedForNeedsYou.message(for: role)] : []),
                            presetName: { role.presetName($0, in: pack) },
                            onHover: { hex, isInside in
                                var trial = store.overrides
                                trial.setColour(role, hex)
                                if isInside {
                                    pending = trial
                                } else if pending == trial {
                                    pending = nil
                                }
                            }
                        )
                    }

                    if hasOverrides {
                        PanelTextAction(title: "Reset all colours", role: .quiet, size: .small) {
                            rejected = nil
                            var overrides = store.overrides
                            overrides.colours = nil
                            store.overrides = overrides
                        }
                    }
                }
                .padding(.top, SettingsLayout.pickerInset)
            }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: isExpanded)
    }
}

/// A colour row: the default, curated presets and a labelled full picker. Also draws the chart series colours.
struct ColourRoleRow: View {
    let title: String
    let presets: [String]
    let packDefault: Color
    @Binding var hex: String?
    let warnings: [String]
    /// Names a preset for VoiceOver and the tooltip.
    var presetName: (String) -> String = { $0 }
    /// A pointer over (true) or off (false) a preset swatch.
    var onHover: ((String, Bool) -> Void)? = nil

    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
            HStack(spacing: 2) {
                Button { hex = nil } label: {
                    HStack(spacing: 4) {
                        swatch(packDefault, selected: hex == nil)
                        Text("Default")
                            .panelFont(size: 10, weight: .medium)
                            .foregroundColor(hex == nil ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    }
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel(Text("Default"))
                .accessibilityAddTraits(hex == nil ? .isSelected : [])

                ForEach(presets, id: \.self) { preset in
                    Button { hex = preset } label: {
                        swatch(Color(hex: preset) ?? .clear, selected: hex == preset)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .onHover { onHover?(preset, $0) }
                    .help(presetName(preset))
                    .accessibilityLabel(Text(verbatim: presetName(preset)))
                    .accessibilityAddTraits(hex == preset ? .isSelected : [])
                }

                ColorPicker(
                    title,
                    selection: Binding(
                        get: { hex.flatMap { Color(hex: $0) } ?? packDefault },
                        set: { hex = $0.hexString }
                    ),
                    supportsOpacity: false
                )
                .labelsHidden()
                .controlSize(.mini)
            }
            ForEach(Array(warnings.enumerated()), id: \.offset) { _, warning in
                Label {
                    Text(warning)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.secondaryText)
            }
        }
    }

    private func swatch(_ color: Color, selected: Bool) -> some View {
        Circle()
            .fill(color)
            .frame(width: 14, height: 14)
            .overlay(Circle().strokeBorder(selected ? TerminalColors.primaryText : TerminalColors.dimmedText, lineWidth: selected ? 2 : 1))
            .frame(width: 24 * panelScale, height: 24 * panelScale)
            .contentShape(Circle())
    }
}
