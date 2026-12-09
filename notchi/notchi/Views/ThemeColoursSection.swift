import SwiftUI

extension ThemeColourRole {
    /// A small curated set per role, filtered to the pack's light or dark scheme; the full picker covers everything else.
    /// Status roles never offer amber (it belongs to Needs you), and text presets are tinted inks, never white or neutral grey.
    func presets(isLight: Bool) -> [String] {
        switch self {
        case .alive, .resting, .asleep, .failed:
            ["#e9f7a1", "#9df2c6", "#8fe6f5", "#d8b8ff", "#f5b0ec", "#ff6b6b", "#9ea6c7"]
        case .needsYou: ["#ffb454", "#ffc66b", "#ff9f43", "#ffd866"]
        case .ground: isLight ? ["#f6f1e7", "#ffffff", "#eef1fa"] : ["#0a0d1a", "#111111", "#1b1b1f", "#0f1b14"]
        case .well: isLight ? ["#e8e2d4", "#e4e4ea", "#dfe4f2"] : ["#161c36", "#222222", "#2a2a30", "#1c2a22"]
        case .textPrimary: isLight ? ["#121a30", "#101828"] : ["#e6e8f2", "#f3efe4", "#fff6e6"]
        case .textSecondary: isLight ? ["#465070", "#4a5568"] : ["#9ea6c7", "#b4c2ab"]
        case .textDim: isLight ? ["#5a6481", "#5b6173"] : ["#7e84a5", "#95a48b"]
        case .promptBubble: ["#0062cc", "#5e5ce6", "#248a3d", "#c93400", "#6b6b70"]
        }
    }
}

extension ThemeColourWarning {
    func message(for role: ThemeColourRole) -> String {
        switch self {
        case .lowContrast: String(localized: "Low contrast: text should reach 4.5:1 on the background.")
        case .hueClash(let other): String(localized: "Close in hue to \(other.title). Needs you works best when it stands apart.")
        case .bandHidden: String(localized: "Hard to see on the notch band, which always stays black.")
        }
    }
}

/// One row per colour role: the pack's default, curated presets and a full colour picker. Choosing Default clears the override.
struct ThemeColoursSection: View {
    @State private var isExpanded = !(ThemeStore.shared.overrides.colours?.isEmpty ?? true)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let store = ThemeStore.shared
        let pack = store.currentPack
        let hasOverrides = !(store.overrides.colours?.isEmpty ?? true)
        let warnings = isExpanded ? ThemePalette.warnings(overrides: store.overrides, pack: pack) : [:]

        VStack(alignment: .leading, spacing: 0) {
            SettingsPickerHeader(
                icon: "eyedropper",
                title: "Colours",
                value: hasOverrides ? String(localized: "Custom") : String(localized: "Default"),
                isExpanded: isExpanded
            ) {
                isExpanded.toggle()
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(ThemeColourRole.allCases, id: \.self) { role in
                        ColourRoleRow(
                            title: role.title,
                            presets: role.presets(isLight: pack.colorScheme == .light),
                            packDefault: role.color(in: pack.palette),
                            hex: Binding(
                                get: { store.overrides.colours?[role.rawValue] },
                                set: { new in
                                    var c = store.overrides.colours ?? [:]
                                    c[role.rawValue] = new
                                    store.overrides.colours = c.isEmpty ? nil : c
                                }
                            ),
                            warnings: (warnings[role] ?? []).map { $0.message(for: role) }
                        )
                    }

                    if hasOverrides {
                        Button("Reset all colours") { store.overrides.colours = nil }
                            .buttonStyle(PressableButtonStyle())
                            .panelFont(size: 11, weight: .medium)
                            .foregroundColor(TerminalColors.secondaryText)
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

    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
                .accessibilityAddTraits(.isHeader)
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

                ForEach(Array(presets.enumerated()), id: \.element) { index, preset in
                    Button { hex = preset } label: {
                        swatch(Color(hex: preset) ?? .clear, selected: hex == preset)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel(Text("Preset \(index + 1)"))
                    .accessibilityValue(Text(verbatim: preset))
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
            .frame(width: 20 * panelScale, height: 20 * panelScale)
            .contentShape(Circle())
    }
}
