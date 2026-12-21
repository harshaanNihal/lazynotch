import SwiftUI

struct ThemesSettingsView: View {
    @Binding var path: [SettingsScreen]
    /// What the last pack pick replaced, so it can be undone.
    @State private var undo: ThemeStore.Snapshot?
    /// The saved theme the last delete removed, so it can be put back. The selection needs no restoring: it is the
    /// pack plus overrides, so the card is selected again as soon as it returns.
    @State private var deletedMix: (mix: ThemeMix, index: Int)?
    /// A hovered Customize option, previewed on the selected card and the pinned strip. Never committed.
    @State private var pending: ThemeOverrides?
    /// Whether the gallery has scrolled away, which is when the pinned strip earns its place.
    @State private var galleryHeight: CGFloat = 0
    @State private var pinsPreview = false
    /// Each card's natural text-block height, so every card in the gallery can share the tallest one in their row.
    @State private var cardBodyHeights: [String: CGFloat] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale

    /// The tallest natural body among the cards sharing a row of the two-column gallery, so a row's cards match
    /// and a row without the taller (customized) card keeps its own height.
    static func rowBodyHeight(index: Int, ids: [String], heights: [String: CGFloat]) -> CGFloat {
        let start = index / 2 * 2
        return ids[start..<min(start + 2, ids.count)].compactMap { heights[$0] }.max() ?? 0
    }

    /// What VoiceOver adds after a card's name: which mode it serves in a followed pair, and whether it is customized.
    private static func cardValue(modeNote: LocalizedStringKey?, customized: Bool) -> Text {
        var parts: [Text] = []
        if let modeNote { parts.append(Text(modeNote)) }
        if customized { parts.append(Text("Customized")) }
        return parts.enumerated().reduce(Text(verbatim: "")) { $0 + ($1.offset > 0 ? Text(verbatim: ", ") : Text(verbatim: "")) + $1.element }
    }

    private let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]

    var body: some View {
        let store = ThemeStore.shared
        ScrollView {
            VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
                gallery(store)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { galleryHeight = $0 }

                ThemeCustomizeSection(path: $path, pending: $pending)

                ChartColoursSection()
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .contentMargins(.bottom, 12 * panelScale, for: .scrollContent)
        // The top fade is 10 pt tall: start the content below it so the first row isn't dimmed at rest.
        .contentMargins(.top, 10 * panelScale, for: .scrollContent)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y > 0 && geometry.contentOffset.y > galleryHeight - 40 * panelScale
        } action: { _, pinned in
            pinsPreview = pinned
        }
        .panelScrollFade(scale: panelScale)
        .safeAreaInset(edge: .top, spacing: 0) {
            if pinsPreview {
                ThemeMiniPreview(theme: .resolve(pack: store.currentPack, overrides: pending ?? store.overrides))
                    .padding(.bottom, 6 * panelScale)
                    .transition(.opacity)
            }
        }
        .animation(Motion.select(store.resolved.motion, reduceMotion: reduceMotion), value: pinsPreview)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func followToggle(_ store: ThemeStore) -> some View {
        let pack = store.pickedPack
        let hint: LocalizedStringKey
        if let twin = ThemeTwins.twin(of: pack) {
            let (dark, light) = ThemeTwins.isLight(pack) ? (twin, pack) : (pack, twin)
            hint = "\(dark.displayName) in dark mode, \(light.displayName) in light mode."
        } else {
            hint = ThemeTwins.isLight(pack)
                ? "\(pack.displayName) has no dark twin, so it stays."
                : "\(pack.displayName) has no light twin, so it stays."
        }
        return SettingsToggleRow(
            icon: "circle.lefthalf.filled", title: "Match system appearance", hint: hint, isOn: store.followsSystem,
            action: { store.setFollowsSystem(!store.followsSystem) }
        )
    }

    private var mixStore: ThemeMixStore { ThemeMixStore.shared }
    private func shownMixes(_ store: ThemeStore) -> [ThemeMix] { store.galleryMixes(mixStore.mixes) }
    private func cardIds(_ store: ThemeStore) -> [String] { store.galleryPacks.map(\.id) + shownMixes(store).map(\.id) }

    /// The saved mix the shown pack and overrides amount to, so one card carries the selection, not two.
    private func activeMix(_ store: ThemeStore) -> ThemeMix? {
        mixStore.mix(pack: store.currentPack, overrides: store.overrides)
    }

    private func mixCard(_ mix: ThemeMix, index: Int, store: ThemeStore) -> some View {
        let pack = ThemePack.pack(id: mix.packId) ?? .night
        let isSelected = activeMix(store)?.id == mix.id
        // Applied while following in the opposite mode, the mix is the pick but the twin is on screen.
        let isHiddenPick = store.showsTwin && store.selection == mix.selection
        return Button {
            let before = store.snapshot
            let replacesEdits = !store.overrides.isEmpty && activeMix(store) == nil
            store.apply(mix.selection)
            undo = replacesEdits ? before : nil
        } label: {
            ThemePackCard(
                name: mix.name,
                moments: String(localized: "From \(pack.displayName)"),
                theme: .resolve(pack: pack, overrides: isSelected ? pending ?? mix.overrides : mix.overrides),
                isSelected: isSelected,
                modeNote: isHiddenPick ? (ThemeTwins.isLight(pack) ? "In light mode" : "In dark mode") : nil,
                minBodyHeight: Self.rowBodyHeight(index: index, ids: cardIds(store), heights: cardBodyHeights),
                onBodyHeight: { cardBodyHeights[mix.id] = $0 }
            )
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(mix.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: Text("Delete theme")) { deletedMix = mixStore.delete(id: mix.id) }
        .contextMenu { Button("Delete theme", role: .destructive) { deletedMix = mixStore.delete(id: mix.id) } }
    }

    private func gallery(_ store: ThemeStore) -> some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            followToggle(store)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Array(store.galleryPacks.enumerated()), id: \.element.id) { index, pack in
                    let isPair = store.followsSystem && (pack.id == store.packId || pack.id == ThemeTwins.twin(of: store.pickedPack)?.id)
                    Button {
                        // While following, either card of the shown pair is already in play: nothing to pick.
                        guard !isPair else { return }
                        let previous = store.snapshot
                        undo = store.select(pack) ? previous : nil
                    } label: {
                        let isSelected = store.currentPack.id == pack.id && activeMix(store) == nil
                        ThemePackCard(
                            name: pack.displayName,
                            moments: pack.momentsLabel,
                            theme: .resolve(pack: pack, overrides: isSelected ? pending ?? store.overrides : ThemeOverrides()),
                            isSelected: isSelected,
                            isCustomized: isSelected && !store.overrides.isEmpty,
                            modeNote: isPair && !isSelected ? (ThemeTwins.isLight(pack) ? "In light mode" : "In dark mode") : nil,
                            minBodyHeight: Self.rowBodyHeight(index: index, ids: cardIds(store), heights: cardBodyHeights),
                            onBodyHeight: { cardBodyHeights[pack.id] = $0 }
                        )
                            .animation(isSelected ? Motion.select(store.resolved.motion, reduceMotion: reduceMotion) : nil, value: pending)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel(pack.displayName)
                    .accessibilityValue(Self.cardValue(modeNote: isPair && store.currentPack.id != pack.id ? (ThemeTwins.isLight(pack) ? "In light mode" : "In dark mode") : nil, customized: store.currentPack.id == pack.id && !store.overrides.isEmpty))
                    .accessibilityAddTraits(store.currentPack.id == pack.id && activeMix(store) == nil ? .isSelected : [])
                }
                ForEach(Array(shownMixes(store).enumerated()), id: \.element.id) { offset, mix in
                    mixCard(mix, index: store.galleryPacks.count + offset, store: store)
                }
            }

            PanelTextAction(
                title: "More themes in Extensions", role: .quiet, size: .small, accessibilityLabel: String(localized: "More themes in Extensions"),
                trailing: { Image(systemName: "chevron.right").panelIcon(size: 8, weight: .semibold) },
                action: { path.append(.extensions) }
            )
            .frame(minHeight: 24 * panelScale, alignment: .leading)

            if let previous = undo {
                HStack(spacing: 6) {
                    Text("Customizations reset")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                    PanelTextAction(title: "Undo", role: .quiet, size: .tiny) {
                        store.restore(previous)
                        undo = nil
                    }
                }
            }

            if let deleted = deletedMix {
                HStack(spacing: 6) {
                    Text("Theme deleted")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                    PanelTextAction(title: "Undo", role: .quiet, size: .tiny) {
                        mixStore.restore(deleted.mix, at: deleted.index)
                        deletedMix = nil
                    }
                }
            }
        }
    }
}

/// The 44pt strip that stays at the top of the Theme page once the gallery has scrolled away: the creature
/// band and one ink line, drawn from whatever the pointer is over, so Font, Corners, Motion and Glow still preview.
private struct ThemeMiniPreview: View {
    let theme: ResolvedTheme
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let palette = theme.palette
        let fontScale = PanelTypography.fontScale(panelScale: panelScale)
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(Array(zip([PetMood.working, .needsYou, .idle], ["A", "B", "C"])), id: \.0) { mood, letter in
                    GlowPet(mood: mood, size: 14, onBand: true, theme: theme, label: letter)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 24)
            .background(palette.bandBlack)
            Text(verbatim: "Refactor auth flow  3 tools · 2m")
                .font(theme.typography.font(size: 10 * fontScale, weight: .medium))
                .foregroundColor(palette.inkPrimary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .background(palette.ground)
        }
        .frame(height: 44 * panelScale)
        .clipShape(RoundedRectangle(cornerRadius: theme.corners.radius(10), style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: theme.corners.radius(10), style: .continuous).stroke(palette.inkDim.opacity(0.3), lineWidth: 1))
        .environment(\.isAnimationPaused, theme.motion == .still)
        .accessibilityHidden(true)
    }
}

/// A live mini preview drawn only from the theme it is given, never from `ThemeStore.shared`
/// (only the Still motion style and Reduce Motion are read from the live theme, since they apply to every card).
struct ThemePackCard: View {
    let name: String
    let moments: String
    let theme: ResolvedTheme
    let isSelected: Bool
    var isCustomized = false
    /// "In dark mode" / "In light mode" on the other card of the pair while following the system.
    var modeNote: LocalizedStringKey? = nil
    /// The tallest text block among the gallery's cards, so a "Customized" line doesn't make one card taller.
    var minBodyHeight: CGFloat = 0
    var onBodyHeight: (CGFloat) -> Void = { _ in }
    @State private var isHovered = false
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let palette = theme.palette
        let fontScale = PanelTypography.fontScale(panelScale: panelScale)
        let shape = RoundedRectangle(cornerRadius: theme.corners.radius(10), style: .continuous)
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
                    .font(theme.typography.font(size: 10 * fontScale, tabular: true))
                    .monospacedDigit()
                    .foregroundColor(palette.inkSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(verbatim: name)
                            .font(theme.typography.font(size: 11 * fontScale, weight: .semibold))
                            .foregroundColor(palette.inkPrimary)
                        Spacer(minLength: 0)
                        // On the name line so the moments line below keeps the card's full width.
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11 * fontScale))
                                .foregroundColor(palette.aliveInk)
                        }
                    }
                    Text(moments)
                        .font(theme.typography.font(size: 10 * fontScale))
                        .foregroundColor(palette.inkSecondary)
                        .lineLimit(1)
                    if let modeNote {
                        Text(modeNote)
                            .font(theme.typography.font(size: 10 * fontScale))
                            .foregroundColor(palette.inkSecondary)
                    }
                    if isCustomized {
                        Text("Customized")
                            .font(theme.typography.font(size: 10 * fontScale))
                            .foregroundColor(palette.inkSecondary)
                    }
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onBodyHeight($0) }
            .frame(minHeight: minBodyHeight, alignment: .topLeading)
            .background {
                // The pack's backdrop under the card's text, as in the panel; cards are paused until selected or hovered.
                // Packs without one keep a plain ground, so their cards render exactly as before.
                if let backdrop = theme.backdrop {
                    ZStack {
                        palette.ground
                        backdrop.body(ThemeEffectContext(theme: theme, animates: !Motion.holds(theme.motion, reduceMotion: reduceMotion, isAnimationPaused: isAnimationPaused || (!isSelected && !isHovered) || ThemeStore.shared.resolved.motion == .still)))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    .clipped()
                } else {
                    palette.ground
                }
            }
        }
        .clipShape(shape)
        // The Still motion style keeps every card still, like Reduce Motion.
        .environment(\.isAnimationPaused, isAnimationPaused || (!isSelected && !isHovered) || ThemeStore.shared.resolved.motion == .still)
        .onHover { isHovered = $0 }
        .themeCardFrame(
            theme,
            shape: shape,
            isSelected: isSelected,
            liftsOnHover: isHovered && (reduceMotion || theme.motion == .still || ThemeStore.shared.resolved.motion == .still)
        )
    }
}

extension View {
    /// Applies a pack's optional framing token (hard border and flat offset shadow, zero blur).
    /// Packs with `ThemeFraming.none` keep the original subtle hairline outline unchanged.
    func themeCardFrame(_ theme: ResolvedTheme, shape: RoundedRectangle, isSelected: Bool = false, liftsOnHover: Bool = false) -> some View {
        let palette = theme.palette
        let framing = theme.framing
        let hasCustomStroke = framing.strokeWidth > 0
        let unselectedColor: Color = hasCustomStroke
            ? (framing.usesPrimaryStroke ? palette.inkPrimary : palette.inkDim).opacity(min(1, framing.strokeOpacity + (liftsOnHover ? 0.2 : 0)))
            : palette.inkDim.opacity(liftsOnHover ? 0.6 : 0.3)
        let strokeWidth: CGFloat = isSelected ? max(2, framing.strokeWidth) : (hasCustomStroke ? framing.strokeWidth : 1)

        return self
            .background {
                if framing.shadowOffset > 0 {
                    shape
                        .fill(palette.inkPrimary.opacity(0.85))
                        .offset(x: framing.shadowOffset, y: framing.shadowOffset)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                shape.stroke(isSelected ? palette.aliveInk : unselectedColor, lineWidth: strokeWidth)
            }
    }
}
