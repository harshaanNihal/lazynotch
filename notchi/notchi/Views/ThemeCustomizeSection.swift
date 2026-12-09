import SwiftUI

/// Display names for the customize choices. Voice is deliberately absent from the section:
/// no view reads `ThemeStore.resolved.voice` yet, so a control would do nothing.
extension AvatarStyle {
    var label: String { self == .sunDisc ? "Sun disc" : rawValue.capitalized }
}
extension ThemeFontDesign {
    var label: String {
        switch self {
        case .rounded: "Rounded"
        case .system: "System"
        case .serif: "Serif"
        case .monospaced: "Mono"
        }
    }
}
extension CornerStyle { var label: String { rawValue.capitalized } }
extension MotionStyle { var label: String { rawValue.capitalized } }
extension GlowStyle { var label: String { rawValue.capitalized } }
extension AccentChoice { var label: String { rawValue.capitalized } }

extension ThemePack {
    /// The font choice this pack's typography corresponds to, for the "Default (...)" hint.
    var fontLabel: String {
        if let family = typography.customFamily { return family }
        return ThemeFontDesign.allCases.first { $0.fontDesign == typography.design }?.label ?? "System"
    }

    /// A copy that draws with `style`, so GlowPet can preview an avatar without touching the live theme.
    func previewing(_ style: AvatarStyle, palette: ThemePalette) -> ThemePack {
        ThemePack(
            id: id, displayName: displayName, palette: palette, typography: typography,
            avatar: style, corners: corners, motion: motion, voice: voice, glow: glow,
            colorScheme: colorScheme
        )
    }
}

struct ThemeCustomizeSection: View {
    var body: some View {
        let store = ThemeStore.shared
        let pack = store.currentPack
        let live = store.resolved

        VStack(alignment: .leading, spacing: 8) {
            Text("Customize")
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.secondaryText)

            CustomizeRow(
                title: "Avatar", defaultName: pack.avatar.label, options: AvatarStyle.allCases,
                selection: Binding(get: { store.overrides.avatar }, set: { store.overrides.avatar = $0 }),
                name: \.label
            ) { style in
                GlowPet(mood: .working, size: 16, pack: pack.previewing(style, palette: live.palette))
            }

            CustomizeRow(
                title: "Accent", defaultName: "Pack", options: AccentChoice.allCases,
                selection: Binding(get: { store.overrides.accent }, set: { store.overrides.accent = $0 }),
                name: \.label
            ) { choice in
                Circle().fill(choice.fill).frame(width: 10, height: 10)
            }

            CustomizeRow(
                title: "Font", defaultName: pack.fontLabel, options: ThemeFontDesign.allCases,
                selection: Binding(get: { store.overrides.fontDesign }, set: { store.overrides.fontDesign = $0 }),
                name: \.label, design: \.fontDesign
            ) { _ in EmptyView() }

            CustomizeRow(
                title: "Corners", defaultName: pack.corners.label, options: CornerStyle.allCases,
                selection: Binding(get: { store.overrides.corners }, set: { store.overrides.corners = $0 }),
                name: \.label
            ) { _ in EmptyView() }

            CustomizeRow(
                title: "Motion", defaultName: pack.motion.label, options: MotionStyle.allCases,
                selection: Binding(get: { store.overrides.motion }, set: { store.overrides.motion = $0 }),
                name: \.label, hint: "Still also follows Reduce Motion."
            ) { _ in EmptyView() }

            CustomizeRow(
                title: "Glow", defaultName: pack.glow.label, options: GlowStyle.allCases,
                selection: Binding(get: { store.overrides.glow }, set: { store.overrides.glow = $0 }),
                name: \.label
            ) { _ in EmptyView() }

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

/// One inline segmented control. A single well slides between segments; `nil` is "Default" (follow the pack).
/// A row too wide for the 450pt panel scrolls sideways rather than wrapping, so the well keeps one line to slide along.
private struct CustomizeRow<Option: Hashable, Leading: View>: View {
    let title: LocalizedStringKey
    let defaultName: String
    let options: [Option]
    @Binding var selection: Option?
    let name: KeyPath<Option, String>
    var design: KeyPath<Option, Font.Design>? = nil
    var hint: LocalizedStringKey? = nil
    @ViewBuilder let leading: (Option) -> Leading

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var well

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)
            ScrollView(.horizontal) {
                HStack(spacing: 2) {
                    segment(isSelected: selection == nil, label: "Default (\(defaultName))", a11y: "Default") {
                        selection = nil
                    } content: {
                        Text("Default").foregroundColor(nil == selection ? TerminalColors.primaryText : TerminalColors.secondaryText)
                        + Text(" (\(defaultName))").foregroundColor(TerminalColors.dimmedText)
                    }
                    ForEach(options, id: \.self) { option in
                        segment(isSelected: selection == option, label: option[keyPath: name], a11y: option[keyPath: name]) {
                            selection = option
                        } content: {
                            Text(option[keyPath: name])
                                .foregroundColor(selection == option ? TerminalColors.primaryText : TerminalColors.secondaryText)
                        } leading: {
                            leading(option)
                        } design: {
                            design.map { option[keyPath: $0] }
                        }
                    }
                }
            }
            .scrollIndicators(.never)
            if let hint {
                Text(hint).panelFont(size: 10).foregroundColor(TerminalColors.dimmedText)
            }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: selection)
    }

    private func segment(
        isSelected: Bool, label: String, a11y: String,
        action: @escaping () -> Void,
        @ViewBuilder content: () -> Text,
        @ViewBuilder leading: () -> some View = { EmptyView() },
        design: () -> Font.Design? = { nil }
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: themedRadius(8))
        return Button(action: action) {
            HStack(spacing: 5) {
                leading()
                content().panelFont(size: 11, weight: .medium, design: design()).lineLimit(1)
            }
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background {
                if isSelected {
                    shape.fill(NightPalette.well).matchedGeometryEffect(id: "well", in: well)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(a11y)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
