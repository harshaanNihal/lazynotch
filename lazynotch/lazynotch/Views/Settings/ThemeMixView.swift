import SwiftUI

/// Theme › Mix your own: the preview stays in place while the parts below it are swapped.
struct ThemeMixView: View {
    let onSave: () -> Void

    enum Part: CaseIterable {
        case window, background, mascots, font, feel

        var title: String {
            switch self {
            case .window: String(localized: "Window")
            case .background: String(localized: "Background")
            case .mascots: String(localized: "Mascots")
            case .font: String(localized: "Font")
            case .feel: String(localized: "Feel", comment: "The part of a theme with its corners, motion and glow.")
            }
        }

        var symbol: String {
            switch self {
            case .window: "macwindow"
            case .background: "photo"
            case .mascots: "face.smiling"
            case .font: "textformat"
            case .feel: "square.on.circle"
            }
        }
    }

    @State private var part: Part
    @State private var showsColours = false
    /// A hovered choice, shown on the stage. Never committed.
    @State private var pending: ThemeOverrides?
    @Environment(\.panelScale) private var panelScale

    init(part: Part = .window, onSave: @escaping () -> Void) {
        _part = State(initialValue: part)
        self.onSave = onSave
    }

    private var store: ThemeStore { .shared }
    private var pack: ThemePack { store.currentPack }

    var body: some View {
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            ThemeStage(theme: .resolve(pack: pack, overrides: pending ?? store.overrides, increaseContrast: store.increaseContrast))
            HStack(spacing: 4 * panelScale) {
                ForEach(Part.allCases, id: \.self) { item in
                    PartTab(title: item.title, isSelected: part == item, action: { part = item; pending = nil }) {
                        Image(systemName: item.symbol)
                            .panelIcon(size: 13)
                            .foregroundColor(part == item ? NightPalette.glowInk : TerminalColors.secondaryText)
                    }
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 12 * panelScale) {
                    choices
                    actions
                    colours
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .contentMargins(.bottom, 12 * panelScale, for: .scrollContent)
            .contentMargins(.top, 6 * panelScale, for: .scrollContent)
            .panelScrollFade(scale: panelScale)
            .id(part)
        }
        // A choice that goes away under the pointer never reports the exit.
        .onChange(of: store.systemIsDark) { pending = nil }
        .onChange(of: showsColours) { pending = nil }
    }

    @ViewBuilder
    private var choices: some View {
        switch part {
        case .window:
            PartGrid(columns: 3) {
                ForEach(PanelLayout.allCases, id: \.self) { layout in
                    cell(\.layout, layout, name: layout.label, hint: layout.hint, isSelected: store.resolved.layout == layout, height: 50) {
                        WindowGlyph(width: layout.homeWidth(.soft) ?? PanelBox.standard.width)
                    }
                }
            }
            if store.resolved.layout == .moment {
                row("Look", PanelLook.allCases, \.look, current: store.resolved.look) { $0.label }
            }
        case .background:
            PartGrid(columns: 5) {
                ForEach(ThemeBackdrop.allCases, id: \.self) { backdrop in
                    cell(\.backdrop, backdrop, name: backdrop.label, isSelected: (store.overrides.backdrop ?? .own(pack)) == backdrop) {
                        swatch(backdrop)
                    }
                }
            }
            if store.increaseContrast {
                Text("Increase contrast is on in System Settings, so no pattern is drawn.")
                    .panelFont(size: 10).foregroundColor(TerminalColors.dimmedText)
            }
        case .mascots:
            Extensions.mascotPart
        case .font:
            PartGrid(columns: 5) {
                fontCell(nil, name: pack.fontLabel, font: pack.typography.font(size: 18 * panelScale, weight: .semibold))
                ForEach(ThemeFontDesign.allCases.filter { pack.typography.customFamily != nil || $0.fontDesign != pack.typography.design }, id: \.self) { design in
                    fontCell(design, name: design.label, font: .system(size: 18 * panelScale, weight: .semibold, design: design.fontDesign))
                }
            }
        case .feel:
            VStack(alignment: .leading, spacing: 10 * panelScale) {
                row("Corners", CornerStyle.allCases, \.corners, current: store.resolved.corners) { $0.label }
                row("Motion", MotionStyle.allCases, \.motion, current: store.resolved.motion) { $0.label }
                row("Glow", GlowStyle.allCases, \.glow, current: store.resolved.glow) { $0.label }
            }
        }
    }

    private func trial<Option>(_ field: WritableKeyPath<ThemeOverrides, Option?>, _ option: Option?) -> ThemeOverrides {
        ThemeCustomizeSection.trial(store.overrides, setting: field, to: option)
    }

    /// Leaving one choice for the next can report the exit last, so only our own preview is cleared.
    private func preview(_ trial: ThemeOverrides, _ isInside: Bool) {
        if isInside { pending = trial } else if pending == trial { pending = nil }
    }

    private func cell<Option>(
        _ field: WritableKeyPath<ThemeOverrides, Option?>, _ option: Option?, name: String, hint: String? = nil, isSelected: Bool, height: CGFloat = 40,
        @ViewBuilder picture: @escaping () -> some View
    ) -> some View {
        PartCell(
            label: name, hint: hint, isSelected: isSelected, height: height,
            onHover: { preview(trial(field, option), $0) },
            action: { store.overrides[keyPath: field] = option }, picture: picture
        )
    }

    private func fontCell(_ design: ThemeFontDesign?, name: String, font: Font) -> some View {
        cell(\.fontDesign, design, name: name, isSelected: store.overrides.fontDesign == design) {
            Text(verbatim: "Ag").font(font).foregroundColor(store.resolved.palette.inkPrimary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(store.resolved.palette.ground)
        }
    }

    /// The pattern as the panel draws it, only stronger: at this size its real strength would show nothing.
    private func swatch(_ backdrop: ThemeBackdrop) -> some View {
        var theme = store.resolved
        theme.backdrop = backdrop.effect(on: pack)
        let isLight = theme.colorScheme == .light
        return PanelGround(theme: theme, bandHeight: 0)
            .environment(\.isAnimationPaused, true)
            .frame(width: 180, height: 100)
            .scaleEffect(0.5 * panelScale)
            .brightness(isLight ? -0.02 : 0.05)
            .contrast(isLight ? 1.8 : 1.6)
    }

    private func row<Option: Hashable>(
        _ title: LocalizedStringKey, _ options: [Option], _ field: WritableKeyPath<ThemeOverrides, Option?>, current: Option, name: @escaping (Option) -> String
    ) -> some View {
        HStack(spacing: 8 * panelScale) {
            Text(title).panelFont(size: 12).foregroundColor(TerminalColors.primaryText).accessibilityHidden(true)
            Spacer(minLength: 0)
            SegmentedChoice(
                options: options,
                selection: Binding(get: { current }, set: { store.overrides[keyPath: field] = $0 }),
                name: name, title: title,
                onHover: { preview(trial(field, $0), $1) }
            )
            .fixedSize()
        }
    }

    // MARK: Saving

    @ViewBuilder
    private var actions: some View {
        let mascots = Extensions.mascots.snapshot
        let isMixed = !store.overrides.isEmpty || mascots != ThemeMascots()
        if isMixed {
            HStack(spacing: 14 * panelScale) {
                if let saved = ThemeMixStore.shared.saved(pack: pack, overrides: store.overrides, mascots: mascots) {
                    Text("Saved as \(saved.name)").panelFont(size: 11).foregroundColor(TerminalColors.secondaryText)
                } else {
                    PanelTextAction(title: "Save as preset", role: .alive, size: .small) {
                        ThemeMixStore.shared.save(pack: pack, overrides: store.overrides, mascots: mascots)
                        onSave()
                    }
                }
                if !store.overrides.isEmpty {
                    PanelTextAction(title: "Reset to \(pack.displayName) defaults", role: .quiet, size: .small) { store.overrides = ThemeOverrides() }
                }
            }
        }
    }

    private var colours: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            SettingsPickerHeader(
                icon: "paintpalette", title: "Colours",
                value: store.overrides.accent == nil && store.overrides.colours == nil ? pack.displayName : String(localized: "Customized"),
                isExpanded: showsColours
            ) { showsColours.toggle() }
            if showsColours { ThemeCustomizeSection(pending: $pending) }
        }
    }
}

/// A panel window's outline, as wide as the real one is beside the others.
private struct WindowGlyph: View {
    let width: CGFloat
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 5, bottomTrailingRadius: 5, style: .continuous)
        shape.strokeBorder(NightPalette.ink, lineWidth: 1.5)
            .overlay(alignment: .top) { Rectangle().fill(NightPalette.ink).frame(height: 5) }
            .clipShape(shape)
            .frame(width: width / 8 * panelScale, height: 24 * panelScale)
    }
}
