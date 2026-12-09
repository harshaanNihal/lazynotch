import SwiftUI

struct ThemesSettingsView: View {
    /// What the last pack pick replaced, so it can be undone.
    @State private var undo: ThemeSelection?
    /// A hovered Customize option, previewed on the selected card only.
    @State private var pending: ThemeOverrides?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        let store = ThemeStore.shared
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(ThemePack.allPacks) { pack in
                    Button {
                        let previous = store.selection
                        undo = store.select(pack) ? previous : nil
                    } label: {
                        let isSelected = store.packId == pack.id
                        ThemePackCard(
                            name: pack.displayName,
                            theme: .resolve(pack: pack, overrides: isSelected ? pending ?? store.overrides : ThemeOverrides()),
                            isSelected: isSelected
                        )
                            .animation(isSelected ? Motion.select(store.resolved.motion, reduceMotion: reduceMotion) : nil, value: pending)
                    }
                    .buttonStyle(NoHighlightButtonStyle())
                    .accessibilityLabel(pack.displayName)
                    .accessibilityAddTraits(store.packId == pack.id ? .isSelected : [])
                }
            }

            if let previous = undo {
                HStack(spacing: 6) {
                    Text("Customizations reset")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                    Button("Undo") {
                        store.apply(previous)
                        undo = nil
                    }
                    .buttonStyle(PressableButtonStyle())
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .widenHitArea(h: 6, v: 5)
                }
            }

            ThemeCustomizeSection(pending: $pending)

            if store.packId == ThemePack.neoMirai.id {
                Text("Neo Mirai is inspired by the Impeccable Neo Mirai world.")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)
            }
        }
    }
}

/// A live mini preview drawn only from the theme it is given, never from `ThemeStore.shared`
/// (the selection outline is the one exception: it uses the current theme's own accent).
private struct ThemePackCard: View {
    let name: String
    let theme: ResolvedTheme
    let isSelected: Bool
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let palette = theme.palette
        let fontScale = PanelTypography.fontScale(panelScale: panelScale)
        let shape = RoundedRectangle(cornerRadius: theme.corners.radius(8), style: .continuous)
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(Array(zip([PetMood.working, .needsYou, .idle], ["A", "B", "C"])), id: \.0) { mood, letter in
                    GlowPet(mood: mood, size: 14, onBand: true, theme: theme, label: letter)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .background(palette.bandBlack)

            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "Refactor auth flow")
                    .font(theme.typography.font(size: 10 * fontScale, weight: .medium))
                    .foregroundColor(palette.inkPrimary)
                Text(verbatim: "3 tools · 2m")
                    .font(theme.typography.font(size: 10 * fontScale))
                    .foregroundColor(palette.inkSecondary)
                HStack {
                    Text(verbatim: name)
                        .font(theme.typography.font(size: 11 * fontScale, weight: .semibold))
                        .foregroundColor(palette.inkPrimary)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11 * fontScale))
                            .foregroundColor(palette.aliveInk)
                    }
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
            .background(palette.ground)
        }
        .clipShape(shape)
        // The Still motion style keeps every card still, like Reduce Motion.
        .environment(\.isAnimationPaused, (!isSelected && !isHovered) || ThemeStore.shared.resolved.motion == .still)
        .onHover { isHovered = $0 }
        .overlay {
            // When the creatures can't wake (Reduce Motion or a Still pack), hover lifts the outline's ink instead.
            let lifts = isHovered && (reduceMotion || theme.motion == .still || ThemeStore.shared.resolved.motion == .still)
            shape.stroke(isSelected ? NightPalette.glowInk : palette.inkDim.opacity(lifts ? 0.6 : 0.3), lineWidth: isSelected ? 2 : 1)
        }
    }
}
