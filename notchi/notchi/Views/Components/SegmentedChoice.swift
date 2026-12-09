import SwiftUI

/// One inline segmented control. A single well slides between segments, and a row too wide for the
/// 450pt panel scrolls sideways rather than wrapping, so the well keeps one line to slide along.
/// `selection` nil is the leading "Default" segment (follows the pack), shown only when `defaultName` is set.
struct SegmentedChoice<Option: Hashable>: View {
    let options: [Option]
    let selection: Binding<Option?>
    let name: (Option) -> String
    var defaultName: String? = nil
    var title: LocalizedStringKey? = nil
    var hint: LocalizedStringKey? = nil
    var design: ((Option) -> Font.Design?)? = nil
    var leading: ((Option) -> AnyView)? = nil
    /// Secondary rows (a range under a provider tab): smaller, shorter, idle segments dimmer.
    var compact = false
    /// Segments share the row's width equally while it fits.
    var expands = false
    /// Hover in (true) or out (false) of a segment; nil option is the "Default" segment.
    var onHover: ((Option?, Bool) -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @Namespace private var well
    @State private var contentWidth: CGFloat = 0
    @State private var viewportWidth: CGFloat = 0

    private var overflows: Bool { contentWidth > viewportWidth + 1 }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 2) {
                    if let defaultName {
                        segment(
                            isSelected: selection.wrappedValue == nil,
                            a11y: String(localized: "Default, \(defaultName)"),
                            action: { selection.wrappedValue = nil },
                            hover: onHover.map { onHover in { onHover(nil, $0) } }
                        ) {
                            Text("Default").foregroundColor(selection.wrappedValue == nil ? TerminalColors.primaryText : TerminalColors.secondaryText)
                            + Text(" (\(defaultName))").foregroundColor(TerminalColors.dimmedText)
                        }
                    }
                    ForEach(options, id: \.self) { option in
                        segment(
                            isSelected: selection.wrappedValue == option, a11y: name(option),
                            action: { selection.wrappedValue = option },
                            hover: onHover.map { onHover in { onHover(option, $0) } },
                            leading: leading?(option),
                            design: design?(option)
                        ) {
                            Text(name(option))
                                .foregroundColor(selection.wrappedValue == option ? TerminalColors.primaryText : TerminalColors.secondaryText)
                        }
                        .id(option)
                    }
                }
                .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { contentWidth = $0 }
                .frame(minWidth: expands ? viewportWidth : nil)
            }
            .scrollIndicators(.never)
            .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { viewportWidth = $0 }
            .mask {
                if overflows {
                    LinearGradient(stops: [.init(color: .black, location: 0.9), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing)
                } else {
                    Color.black
                }
            }
            .onAppear {
                if let selected = selection.wrappedValue { proxy.scrollTo(selected, anchor: .center) }
            }
            }
            if let hint {
                Text(hint).panelFont(size: 10).foregroundColor(TerminalColors.dimmedText)
            }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: selection.wrappedValue)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title.map { Text($0) } ?? Text(verbatim: ""))
    }

    private func segment(
        isSelected: Bool, a11y: String,
        action: @escaping () -> Void,
        hover: ((Bool) -> Void)? = nil,
        leading: AnyView? = nil,
        design: Font.Design? = nil,
        @ViewBuilder content: () -> Text
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: themedRadius(8))
        return Button(action: action) {
            HStack(spacing: 5) {
                if let leading { leading }
                content().panelFont(size: compact ? 10 : 11, weight: .medium, design: design).lineLimit(1)
            }
            .padding(.horizontal, 8 * panelScale)
            .frame(maxWidth: expands ? .infinity : nil)
            .frame(height: (compact ? 20 : 24) * panelScale)
            .background {
                if isSelected {
                    shape.fill(NightPalette.well).matchedGeometryEffect(id: "well", in: well)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { hover?($0) }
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
        title: LocalizedStringKey? = nil,
        hint: LocalizedStringKey? = nil,
        compact: Bool = false,
        expands: Bool = false
    ) {
        self.init(
            options: options,
            selection: Binding<Option?>(
                get: { selection.wrappedValue },
                set: { if let value = $0 { selection.wrappedValue = value } }
            ),
            name: name,
            title: title,
            hint: hint,
            compact: compact,
            expands: expands
        )
    }
}
