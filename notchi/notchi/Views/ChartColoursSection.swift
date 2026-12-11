import SwiftUI

/// Settings > Theme > Customize: the colours charts draw each series in. Provider dots and prompts are not affected.
struct ChartColoursSection: View {
    var body: some View {
        let chart = ChartPalette.current
        let palette = ThemeStore.shared.resolved.palette

        VStack(alignment: .leading, spacing: 8) {
            Text("Chart colours")
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.secondaryText)
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 4) {
                Text("Series colours")
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.dimmedText)
                SegmentedChoice(
                    options: ChartPaletteChoice.allCases,
                    selection: Binding(get: { chart.choice }, set: { chart.choice = $0 }),
                    name: { $0.label },
                    title: "Series colours",
                    hint: "Charts only. Provider dots and prompts keep the theme's colours."
                )
            }

            HStack(spacing: 10) {
                ForEach(ChartSeries.allCases, id: \.self) { series in
                    HStack(spacing: 4) {
                        Circle().fill(chart.tone(for: series, in: palette)).frame(width: 10, height: 10)
                        Text(series.title)
                            .panelFont(size: 10, weight: .medium)
                            .foregroundColor(TerminalColors.secondaryText)
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            if chart.choice == .custom {
                ForEach(ChartSeries.allCases, id: \.self) { series in
                    ColourRoleRow(
                        title: series.title,
                        presets: series.presets,
                        packDefault: series.brandTone(in: palette),
                        hex: Binding(get: { chart.customHexes[series.rawValue] }, set: { chart.setCustom($0, for: series) }),
                        warnings: [],
                        presetName: { ThemeColourRole.sharedPresetName($0) }
                    )
                }
            }

            ForEach(Array(chart.warnings(in: palette).enumerated()), id: \.offset) { _, warning in
                Label {
                    Text(warning.message)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                }
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.secondaryText)
            }

            if chart.hasCustomisation {
                PanelTextAction(title: "Reset chart colours", role: .quiet, size: .small) { chart.reset() }
            }
        }
    }
}

extension ChartSeries {
    /// Moon ink, teal and the brand tones, then a few spares; the full picker covers everything else.
    var presets: [String] {
        ["#c3c9e6", "#55c2d1", "#d97857", "#6670f1", "#f5cc42", "#4fc3d7", "#9df2c6", "#d8b8ff"]
    }
}
