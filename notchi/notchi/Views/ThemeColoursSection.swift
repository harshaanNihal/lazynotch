import SwiftUI

extension ThemeColourRole {
    /// A small curated set per role; the full picker covers everything else.
    var presets: [String] {
        switch self {
        case .alive, .needsYou, .resting, .asleep, .failed:
            ["#e9f7a1", "#9df2c6", "#8fe6f5", "#d8b8ff", "#f5b0ec", "#ffb454", "#ff6b6b", "#9ea6c7"]
        case .ground: ["#0a0d1a", "#111111", "#1b1b1f", "#0f1b14", "#f6f1e7", "#ffffff"]
        case .well: ["#161c36", "#222222", "#2a2a30", "#1c2a22", "#e8e2d4", "#e4e4ea"]
        case .textPrimary: ["#e6e8f2", "#ffffff", "#f3efe4", "#1d1d1f", "#101828"]
        case .textSecondary: ["#9ea6c7", "#b4b4bb", "#6e6e73", "#4a5568"]
        case .textDim: ["#7e84a5", "#8e8e93", "#6e6e73", "#5b6173"]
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
    var body: some View {
        let store = ThemeStore.shared
        let pack = store.currentPack
        let warnings = ThemePalette.warnings(overrides: store.overrides, pack: pack)

        VStack(alignment: .leading, spacing: 8) {
            Text("Colours")
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.secondaryText)
                .accessibilityAddTraits(.isHeader)

            ForEach(ThemeColourRole.allCases, id: \.self) { role in
                ColourRoleRow(
                    title: role.title,
                    presets: role.presets,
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

            if !(store.overrides.colours?.isEmpty ?? true) {
                Button("Reset all colours") { store.overrides.colours = nil }
                    .buttonStyle(PressableButtonStyle())
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
            }
        }
    }
}

/// A colour row: the default, curated presets and a labelled full picker. Also draws the chart series colours.
struct ColourRoleRow: View {
    let title: String
    let presets: [String]
    let packDefault: Color
    @Binding var hex: String?
    let warnings: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 6) {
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
                    .accessibilityLabel(Text(verbatim: preset))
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
            .overlay(Circle().strokeBorder(TerminalColors.primaryText.opacity(selected ? 1 : 0.25), lineWidth: selected ? 2 : 1))
    }
}
