import SwiftUI

/// Settings › Theme. Presets fill in every part of the look; Mix your own swaps one part at a time and saves the result as a preset.
struct ThemesSettingsView: View {
    private enum Tab: Hashable { case presets, browse, mix }

    /// What the last preset replaced, so it can be undone.
    private struct Before {
        let theme: ThemeStore.Snapshot
        let mascots: ThemeMascots
    }

    /// Changing the size or the window rebuilds the page, which must not leave Mix your own.
    @MainActor private static var lastTab = Tab.presets
    #if DEBUG
    /// Screenshots only.
    @MainActor static func start(atMix: Bool) { lastTab = atMix ? .mix : .browse }
    #endif
    @State private var tab = Self.lastTab
    @State private var undo: Before?
    /// The saved theme the last delete removed, so it can be put back. The selection needs no restoring: it is the
    /// pack plus overrides, so the card is selected again as soon as it returns.
    @State private var deletedMix: (mix: ThemeMix, index: Int)?
    /// Each card's natural text-block height, so every card in the gallery can share the tallest one in their row.
    @State private var cardBodyHeights: [String: CGFloat] = [:]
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
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsPageHeader(String(localized: "Theme")) {
                QuietTabs(
                    items: [
                        QuietTabItem(id: Tab.presets, title: String(localized: "Presets")),
                        QuietTabItem(id: Tab.browse, title: String(localized: "Browse")),
                        QuietTabItem(id: Tab.mix, title: String(localized: "Mix your own")),
                    ],
                    selection: $tab, size: .compact
                )
                .fixedSize()
            }
            switch tab {
            case .presets: presets
            case .browse: ThemeBrowseView()
            case .mix: ThemeMixView(onSave: { tab = .presets })
            }
        }
        .onChange(of: tab) { _, now in Self.lastTab = now }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var presets: some View {
        ScrollView {
            gallery(ThemeStore.shared).frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .contentMargins(.bottom, 12 * panelScale, for: .scrollContent)
        // The top fade is 10 pt tall: start the content below it so the first row isn't dimmed at rest.
        .contentMargins(.top, 10 * panelScale, for: .scrollContent)
        .panelScrollFade(scale: panelScale)
        // Below the scroll, so it shows wherever the picked card is.
        .safeAreaInset(edge: .bottom, spacing: 0) { undoRows(ThemeStore.shared) }
    }

    @ViewBuilder
    private func undoRows(_ store: ThemeStore) -> some View {
        if undo != nil || deletedMix != nil {
            VStack(alignment: .leading, spacing: 2) {
                if let previous = undo {
                    HStack(spacing: 6) {
                        Text("Your changes were replaced")
                            .panelFont(size: 11)
                            .foregroundColor(TerminalColors.secondaryText)
                        PanelTextAction(title: "Undo", role: .quiet, size: .small) {
                            store.restore(previous.theme)
                            Extensions.mascots.restore(previous.mascots)
                            undo = nil
                        }
                    }
                }

                if let deleted = deletedMix {
                    HStack(spacing: 6) {
                        Text("Theme deleted")
                            .panelFont(size: 11)
                            .foregroundColor(TerminalColors.secondaryText)
                        PanelTextAction(title: "Undo", role: .quiet, size: .small) {
                            mixStore.restore(deleted.mix, at: deleted.index)
                            deletedMix = nil
                        }
                    }
                }
            }
            .padding(.vertical, 6 * panelScale)
        }
    }

    private var before: Before { Before(theme: ThemeStore.shared.snapshot, mascots: Extensions.mascots.snapshot) }

    private func pick(_ pack: ThemePack) {
        let before = before
        var replaced = ThemeStore.shared.select(pack)
        if !Extensions.mascots.keepsOnPreset, before.mascots != ThemeMascots() {
            Extensions.mascots.restore(ThemeMascots())
            replaced = true
        }
        undo = replaced ? before : nil
    }

    private func pick(_ mix: ThemeMix) {
        let before = before
        let store = ThemeStore.shared
        let replacesEdits = store.hasEdits && (store.showsTwin || activeMix(store) == nil)
        ThemeStore.shared.apply(mix)
        if let mascots = mix.mascots { Extensions.mascots.restore(mascots) }
        undo = replacesEdits || Extensions.mascots.snapshot != before.mascots || store.size != before.theme.size ? before : nil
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
    private func cardIds(_ store: ThemeStore) -> [String] { mixStore.mixes.map(\.id) + ThemePack.allPacks.map(\.id) }

    /// The saved mix the shown pack and overrides amount to, so one card carries the selection, not two.
    private func activeMix(_ store: ThemeStore) -> ThemeMix? {
        mixStore.mix(pack: store.currentPack, overrides: store.overrides, mascots: Extensions.mascots.snapshot, size: store.resolved.size)
    }

    private func mixCard(_ mix: ThemeMix, index: Int, store: ThemeStore) -> some View {
        let pack = ThemePack.pack(id: mix.packId) ?? .night
        let isSelected = activeMix(store)?.id == mix.id
        // Applied while following in the opposite mode, the mix is the pick but the twin is on screen.
        let isHiddenPick = store.showsTwin && store.selection == mix.selection
        return Button {
            pick(mix)
        } label: {
            ThemePackCard(
                name: mix.name,
                moments: String(localized: "From \(pack.displayName)"),
                theme: .resolve(pack: pack, overrides: mix.overrides),
                isSelected: isSelected,
                modeNote: isHiddenPick ? (ThemeTwins.isLight(pack) ? "In light mode" : "In dark mode") : nil,
                minBodyHeight: Self.rowBodyHeight(index: index, ids: cardIds(store), heights: cardBodyHeights),
                onBodyHeight: { cardBodyHeights[mix.id] = $0 }
            )
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(mix.name)
        .accessibilityValue(Self.cardValue(modeNote: isHiddenPick ? (ThemeTwins.isLight(pack) ? "In light mode" : "In dark mode") : nil, customized: false))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityAction(named: Text("Delete theme")) { deletedMix = mixStore.delete(id: mix.id) }
        .contextMenu { Button("Delete theme", role: .destructive) { deletedMix = mixStore.delete(id: mix.id) } }
    }

    /// What sets a theme apart in a word: its cards, or that it has none.
    private static func cardLine(_ theme: ResolvedTheme) -> String {
        theme.layout.usesCards ? String(localized: "\(theme.material.label) cards", comment: "A theme's line in the gallery, for example Glass cards.") : theme.layout.windowName
    }

    private func gallery(_ store: ThemeStore) -> some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            followToggle(store)
            LazyVGrid(columns: columns, spacing: 8) {
                // What you saved comes first.
                ForEach(Array(mixStore.mixes.enumerated()), id: \.element.id) { index, mix in
                    mixCard(mix, index: index, store: store)
                }
                ForEach(Array(ThemePack.allPacks.enumerated()), id: \.element.id) { offset, pack in
                    let index = mixStore.mixes.count + offset
                    let isPair = store.followsSystem && (pack.id == store.packId || pack.id == ThemeTwins.twin(of: store.pickedPack)?.id)
                    Button {
                        // While following, either card of an unchanged pair is already in play: nothing to pick.
                        guard !isPair || store.hasEdits || activeMix(store) != nil else { return }
                        pick(pack)
                    } label: {
                        let isSelected = store.currentPack.id == pack.id && activeMix(store) == nil
                        let theme = ResolvedTheme.resolve(pack: pack, overrides: isSelected ? store.overrides : ThemeOverrides())
                        ThemePackCard(
                            name: pack.displayName,
                            moments: Self.cardLine(theme),
                            theme: theme,
                            isSelected: isSelected,
                            isCustomized: isSelected && !store.overrides.isEmpty,
                            modeNote: isPair && store.currentPack.id != pack.id ? (ThemeTwins.isLight(pack) ? "In light mode" : "In dark mode") : nil,
                            minBodyHeight: Self.rowBodyHeight(index: index, ids: cardIds(store), heights: cardBodyHeights),
                            onBodyHeight: { cardBodyHeights[pack.id] = $0 }
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                    .themeRemoval(pack)
                    .help(pack.momentsLabel)
                    .accessibilityLabel(pack.displayName)
                    .accessibilityValue(Self.cardValue(modeNote: isPair && store.currentPack.id != pack.id ? (ThemeTwins.isLight(pack) ? "In light mode" : "In dark mode") : nil, customized: store.currentPack.id == pack.id && activeMix(store) == nil && !store.overrides.isEmpty))
                    .accessibilityAddTraits(store.currentPack.id == pack.id && activeMix(store) == nil ? .isSelected : [])
                }
            }

            credits
        }
    }

    /// The projects some presets follow, once each.
    private var credits: some View {
        let packs = ThemePack.allPacks.filter { pack in
            pack.inspiration != nil && ThemePack.allPacks.first { $0.inspiration == pack.inspiration }?.id == pack.id
        }
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(packs) { pack in
                if let project = pack.inspiration {
                    Text("\(pack.displayName) is inspired by \(project.lastPathComponent). Not affiliated with it.")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                    PanelTextAction(
                        title: "Open the project", role: .quiet, size: .tiny,
                        accessibilityLabel: String(localized: "Open \(project.lastPathComponent) on GitHub"),
                        action: { NSWorkspace.shared.open(project) }
                    )
                    .frame(minHeight: 24 * panelScale, alignment: .leading)
                }
            }
        }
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
            .padding(.vertical, 8)
            .padding(.horizontal, theme.layout.usesCards ? theme.material.inset(9) : 8)
            // The theme's own card, as the panel draws it.
            .background { if theme.layout.usesCards { CardSurface(theme: theme, radius: theme.corners.radius(8)) } }
            .padding(theme.layout.usesCards ? 8 : 0)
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

private extension View {
    /// A theme added on this Mac can be taken off it from its card.
    @ViewBuilder
    func themeRemoval(_ pack: ThemePack) -> some View {
        if ThemeLibrary.shared.installed.contains(where: { $0.id == pack.id }) {
            accessibilityAction(named: Text("Remove theme")) { ThemeBrowser.shared.remove(pack.id) }
                .contextMenu { Button("Remove theme", role: .destructive) { ThemeBrowser.shared.remove(pack.id) } }
        } else { self }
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
