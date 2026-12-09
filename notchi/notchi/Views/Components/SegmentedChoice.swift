import SwiftUI

/// One inline segmented control. A single well slides between segments, and a row too wide for the
/// 450pt panel scrolls sideways rather than wrapping, so the well keeps one line to slide along.
/// `selection` nil is the leading "Default" segment (follows the pack), shown only when `defaultName` is set.
struct SegmentedChoice<Option: Hashable>: View {
    let options: [Option]
    let selection: Binding<Option?>
    let name: (Option) -> String
    var defaultName: String? = nil
    var hint: LocalizedStringKey? = nil
    var design: ((Option) -> Font.Design?)? = nil
    var leading: ((Option) -> AnyView)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var well

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ScrollView(.horizontal) {
                HStack(spacing: 2) {
                    if let defaultName {
                        segment(
                            isSelected: selection.wrappedValue == nil, a11y: String(localized: "Default"),
                            action: { selection.wrappedValue = nil }
                        ) {
                            Text("Default").foregroundColor(selection.wrappedValue == nil ? TerminalColors.primaryText : TerminalColors.secondaryText)
                            + Text(" (\(defaultName))").foregroundColor(TerminalColors.dimmedText)
                        }
                    }
                    ForEach(options, id: \.self) { option in
                        segment(
                            isSelected: selection.wrappedValue == option, a11y: name(option),
                            action: { selection.wrappedValue = option },
                            leading: leading?(option),
                            design: design?(option)
                        ) {
                            Text(name(option))
                                .foregroundColor(selection.wrappedValue == option ? TerminalColors.primaryText : TerminalColors.secondaryText)
                        }
                    }
                }
            }
            .scrollIndicators(.never)
            if let hint {
                Text(hint).panelFont(size: 10).foregroundColor(TerminalColors.dimmedText)
            }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: selection.wrappedValue)
    }

    private func segment(
        isSelected: Bool, a11y: String,
        action: @escaping () -> Void,
        leading: AnyView? = nil,
        design: Font.Design? = nil,
        @ViewBuilder content: () -> Text
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: themedRadius(8))
        return Button(action: action) {
            HStack(spacing: 5) {
                if let leading { leading }
                content().panelFont(size: 11, weight: .medium, design: design).lineLimit(1)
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

extension SegmentedChoice {
    /// For a setting that always has a value: every option is selectable and none is "Default".
    init(
        options: [Option],
        selection: Binding<Option>,
        name: @escaping (Option) -> String,
        hint: LocalizedStringKey? = nil
    ) {
        self.init(
            options: options,
            selection: Binding<Option?>(
                get: { selection.wrappedValue },
                set: { if let value = $0 { selection.wrappedValue = value } }
            ),
            name: name,
            hint: hint
        )
    }
}
