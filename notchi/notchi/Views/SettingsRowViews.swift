import SwiftUI

struct NoHighlightButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        // Image previews and sprite targets should retain their colors while pressed.
        configuration.label
    }
}

struct SettingsStatusBadge: View {
    /// Plain coloured text: status is words, never a pill.
    let text: String
    let color: Color

    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Text(text)
            .panelFont(size: 10, weight: .medium)
            .foregroundColor(color)
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: 160 * panelScale, alignment: .trailing)
            .fixedSize(horizontal: true, vertical: false)
    }
}

struct SettingsRowView<Trailing: View>: View {
    private enum Icon {
        case symbol(String)
        /// A template image in the asset catalog, for icons SF Symbols doesn't have.
        case asset(String)
        case view(AnyView)
    }

    private let icon: Icon
    let title: LocalizedStringKey
    @ViewBuilder let trailing: () -> Trailing

    @Environment(\.panelScale) private var panelScale

    private static var iconSize: CGFloat { 12 }
    // SF Symbols at a 12pt font draw about 16pt wide, so an image icon needs a bigger box to match them.
    private static var assetIconSize: CGFloat { 16 }
    private static var iconColumnWidth: CGFloat { 20 }
    private static var iconSpacing: CGFloat { 8 }
    /// Where the title text starts, so a hint under the row can line up with it.
    static func titleInset(panelScale: CGFloat) -> CGFloat { iconColumnWidth * panelScale + iconSpacing }

    init(icon: String, title: LocalizedStringKey, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.icon = .symbol(icon)
        self.title = title
        self.trailing = trailing
    }

    init(leading: AnyView, title: LocalizedStringKey, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.icon = .view(leading)
        self.title = title
        self.trailing = trailing
    }

    init(assetIcon: String, title: LocalizedStringKey, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.icon = .asset(assetIcon)
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: Self.iconSpacing) {
            iconView
                .foregroundColor(TerminalColors.secondaryText)
                .frame(width: Self.iconColumnWidth * panelScale)

            Text(title)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)

            Spacer()

            trailing()
        }
        .padding(.vertical, SettingsLayout.rowVerticalPadding)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var iconView: some View {
        switch icon {
        case .symbol(let name):
            Image(systemName: name)
                .panelIcon(size: Self.iconSize)
        case .view(let view):
            view.accessibilityHidden(true)
        case .asset(let name):
            Image(name)
                .renderingMode(.template)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: Self.assetIconSize * panelScale, height: Self.assetIconSize * panelScale)
        }
    }
}

struct ToggleSwitch: View {
    let isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        ZStack(alignment: isOn ? .trailing : .leading) {
            Capsule()
                .fill(isOn ? NightPalette.glowInk : NightPalette.slateDeep)
                .frame(width: 32 * panelScale, height: 18 * panelScale)

            Circle()
                .fill(isOn ? ThemeStore.shared.resolved.palette.onAliveInk : NightPalette.ink)
                .frame(width: 14 * panelScale, height: 14 * panelScale)
                .padding(2 * panelScale)
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: isOn)
    }
}

/// A group label inside a settings page: the kicker role with the header trait.
struct SettingsKicker: View {
    let title: LocalizedStringKey
    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title)
            .panelKicker()
            .accessibilityAddTraits(.isHeader)
            .padding(.top, SettingsLayout.sectionSpacing)
    }
}

/// A short note under a settings row, left-aligned with the row's title text.
struct SettingsHint: View {
    let text: LocalizedStringKey
    @Environment(\.panelScale) private var panelScale

    init(_ text: LocalizedStringKey) { self.text = text }

    var body: some View {
        Text(text)
            .panelFont(size: 10)
            .foregroundColor(TerminalColors.dimmedText)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
    }
}

/// A hover well behind a pressable settings row: 6pt radius, 8pt wider than the row on each side.
private struct SettingsRowHover: ViewModifier {
    @Environment(\.panelScale) private var panelScale
    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 8 * panelScale)
            .background(
                RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous)
                    .fill(isHovered ? TerminalColors.hoverBackground : .clear)
            )
            .padding(.horizontal, -8 * panelScale)
            .onHover { isHovered = $0 }
    }
}

/// One settings row with a switch: the single place that gives VoiceOver the switch's On/Off state.
struct SettingsToggleRow: View {
    let icon: String
    let title: LocalizedStringKey
    var accessibilityLabel: LocalizedStringKey?
    /// A short note under the row, aligned with the title.
    var hint: LocalizedStringKey?
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            toggle
            if let hint { SettingsHint(hint) }
        }
    }

    private var toggle: some View {
        let state = isOn ? String(localized: "On") : String(localized: "Off")
        return Button(action: action) {
            SettingsRowView(icon: icon, title: title) {
                ToggleSwitch(isOn: isOn)
            }
        }
        .buttonStyle(PressableButtonStyle())
        .modifier(SettingsRowHover())
        .accessibilityLabel(Text(accessibilityLabel ?? title))
        .accessibilityValue(state)
        .accessibilityAddTraits(.isToggle)
    }
}

struct SettingsPicker<Content: View>: View {
    let rowCount: Int
    @ViewBuilder let content: () -> Content

    var body: some View {
        // The page already scrolls, so a long list grows instead of nesting a second scroll view.
        rows
        .padding(.top, SettingsLayout.pickerInset)
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.pickerRowSpacing) {
            content()
        }
        .padding(.vertical, SettingsLayout.pickerInset)
    }
}

/// The current value and expand chevron on the right of a collapsible picker's row.
struct SettingsPickerValue: View {
    let value: String
    let isExpanded: Bool
    var lineLimit: Int?
    var truncationMode: Text.TruncationMode = .tail

    var body: some View {
        HStack(spacing: 4) {
            Text(value)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .lineLimit(lineLimit)
                .truncationMode(truncationMode)
            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                .panelIcon(size: 10)
                .foregroundColor(TerminalColors.dimmedText)
                .accessibilityHidden(true)
        }
    }
}

/// The row that expands or collapses a settings picker.
struct SettingsPickerHeader: View {
    let icon: String
    var leading: AnyView? = nil
    let title: LocalizedStringKey
    let value: String
    let isExpanded: Bool
    var valueLineLimit: Int?
    var valueTruncationMode: Text.TruncationMode = .tail
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            if let leading {
                SettingsRowView(leading: leading, title: title) { pickerValue }
            } else {
                SettingsRowView(icon: icon, title: title) { pickerValue }
            }
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityValue(isExpanded ? Text("Expanded") : Text("Collapsed"))
    }

    private var pickerValue: some View {
        SettingsPickerValue(
            value: value,
            isExpanded: isExpanded,
            lineLimit: valueLineLimit,
            truncationMode: valueTruncationMode
        )
    }
}

/// The padding, selected fill and corner radius every picker option row shares.
extension View {
    func settingsPickerOptionChrome(isSelected: Bool) -> some View {
        padding(.horizontal, SettingsLayout.pickerOptionHorizontalPadding)
            .padding(.vertical, SettingsLayout.pickerOptionVerticalPadding)
            .background(isSelected ? TerminalColors.hoverBackground : Color.clear)
            .cornerRadius(themedRadius(6))
            .contentShape(Rectangle())
    }
}

/// The inside of a picker option: a selection dot, optional leading view, title with optional subtitle, hint, optional trailing view.
struct SettingsPickerOptionLabel: View {
    let title: String
    var subtitle: String?
    let isSelected: Bool
    var hint: String?
    var leading: AnyView?
    var trailing: AnyView?

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isSelected ? NightPalette.glowInk : Color.clear)
                .frame(width: 6, height: 6)
            leading
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(isSelected ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                }
            }
            Spacer()
            if let hint {
                Text(hint)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)
            }
            trailing
        }
    }
}

/// One choice in a `SettingsPicker`.
struct SettingsPickerOption: View {
    let title: String
    var subtitle: String?
    let isSelected: Bool
    var hint: String?
    var leading: AnyView?
    var trailing: AnyView?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SettingsPickerOptionLabel(
                title: title, subtitle: subtitle, isSelected: isSelected,
                hint: hint, leading: leading, trailing: trailing
            )
            .settingsPickerOptionChrome(isSelected: isSelected)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A settings row title (a header for VoiceOver) above a segmented choice.
struct SettingsChoiceRow<Option: Hashable>: View {
    let title: LocalizedStringKey
    let icon: String
    let selection: Binding<Option>
    let options: [Option]
    let name: (Option) -> String
    var hint: LocalizedStringKey?
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: icon, title: title) { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            SegmentedChoice(options: options, selection: selection, name: name, title: title, hint: hint)
                .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
        }
    }
}

extension SettingsChoiceRow where Option: CaseIterable, Option.AllCases == [Option] {
    init(_ title: LocalizedStringKey, icon: String, _ selection: Binding<Option>, name: KeyPath<Option, String>, hint: LocalizedStringKey? = nil) {
        self.init(title: title, icon: icon, selection: selection, options: Option.allCases, name: { $0[keyPath: name] }, hint: hint)
    }
}

/// A settings row that pushes a subscreen on tap.
struct SettingsNavigationRow: View {
    let icon: String
    let title: LocalizedStringKey
    var value: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            SettingsRowView(icon: icon, title: title) {
                HStack(spacing: 6) {
                    if let value {
                        Text(verbatim: value)
                            .panelFont(size: 11)
                            .foregroundColor(TerminalColors.secondaryText)
                    }
                    Image(systemName: "chevron.right")
                        .panelIcon(size: 10, weight: .semibold)
                        .foregroundColor(TerminalColors.dimmedText)
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(PressableButtonStyle())
        .modifier(SettingsRowHover())
        .accessibilityLabel(Text(title))
        .accessibilityValue(value ?? "")
    }
}

extension View {
    /// Shared single-line field styling inside settings pages.
    func settingsTextFieldStyle() -> some View {
        self
            .panelFont(size: 11)
            .foregroundColor(TerminalColors.primaryText)
            .padding(.horizontal, SettingsLayout.fieldHorizontalPadding)
            .padding(.vertical, SettingsLayout.fieldVerticalPadding)
            .background(NightPalette.ink.opacity(0.06))
            .cornerRadius(themedRadius(6))
    }
}
