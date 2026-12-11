import SwiftUI

/// One inline segmented control. A single well slides between segments, and a row too wide for the
/// 450pt panel wraps onto a second line, so every choice stays visible.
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
    /// Drawn before the "Default" label, so the default can show what it is as well as name it.
    var defaultLeading: AnyView? = nil
    /// Nothing is selected, not even "Default": another control owns the setting right now.
    var noSelection = false
    /// Secondary rows (a range under a provider tab): smaller, shorter, idle segments dimmer.
    var compact = false
    /// Segments share the row's width equally while it fits.
    var expands = false
    /// Hover in (true) or out (false) of a segment; nil option is the "Default" segment.
    var onHover: ((Option?, Bool) -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @Namespace private var well

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SegmentFlow(spacing: 2, expands: expands) {
                if let defaultName {
                    let defaultSelected = !noSelection && selection.wrappedValue == nil
                    segment(
                        isSelected: defaultSelected,
                        a11y: String(localized: "Default, \(defaultName)"),
                        action: { selection.wrappedValue = nil },
                        hover: onHover.map { onHover in { onHover(nil, $0) } },
                        leading: defaultLeading
                    ) {
                        Text("Default").foregroundColor(defaultSelected ? TerminalColors.primaryText : TerminalColors.secondaryText)
                        + Text(" (\(defaultName))").foregroundColor(TerminalColors.dimmedText)
                    }
                }
                ForEach(options, id: \.self) { option in
                    let isSelected = !noSelection && selection.wrappedValue == option
                    segment(
                        isSelected: isSelected, a11y: name(option),
                        action: { selection.wrappedValue = option },
                        hover: onHover.map { onHover in { onHover(option, $0) } },
                        leading: leading?(option),
                        design: design?(option)
                    ) {
                        Text(name(option))
                            .foregroundColor(isSelected ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    }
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
        let shape = RoundedRectangle(cornerRadius: themedRadius(6))
        return Button(action: action) {
            HStack(spacing: 6) {
                if let leading { leading }
                content()
                    .panelFont(size: compact ? 10 : 11, weight: isSelected ? .semibold : .medium, design: design)
                    .lineLimit(1)
                    // The well alone is 1.15:1 on most grounds, so the pick also carries weight and a 2pt underline.
                    .overlay(alignment: .bottom) {
                        if isSelected {
                            Rectangle().fill(TerminalColors.primaryText).frame(height: 2).offset(y: 4)
                        }
                    }
            }
            .padding(.horizontal, 8 * panelScale)
            .frame(maxWidth: expands ? .infinity : nil)
            .frame(height: (compact ? 22 : 24) * panelScale)
            .background {
                if isSelected {
                    shape.fill(NightPalette.well)
                        .matchedGeometryEffect(id: "well", in: well)
                }
            }
            .contentShape(shape)
            .widenHitArea(v: compact ? 1 : 0)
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

/// Lays segments on one line, and wraps to the next only when they do not fit. With `expands`, a single line shares the spare width equally.
private struct SegmentFlow: Layout {
    var spacing: CGFloat
    var expands: Bool

    private struct Item { let index: Int; let size: CGSize }

    private func rowWidth(_ row: [Item]) -> CGFloat {
        var total: CGFloat = 0
        for item in row { total += item.size.width }
        return total + spacing * CGFloat(max(row.count - 1, 0))
    }

    private func rowHeight(_ row: [Item]) -> CGFloat {
        row.map { $0.size.height }.max() ?? 0
    }

    private func rows(_ subviews: Subviews, width: CGFloat) -> [[Item]] {
        var rows: [[Item]] = [[]]
        var x: CGFloat = 0
        for (i, sub) in subviews.enumerated() {
            let size = sub.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width { rows.append([]); x = 0 }
            rows[rows.count - 1].append(Item(index: i, size: size))
            x += size.width + spacing
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = rows(subviews, width: width)
        var height = spacing * CGFloat(rows.count - 1)
        var widest: CGFloat = 0
        for row in rows {
            height += rowHeight(row)
            widest = max(widest, rowWidth(row))
        }
        return CGSize(width: expands && width.isFinite ? width : widest, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = rows(subviews, width: bounds.width)
        var y = bounds.minY
        for row in rows {
            let used = rowWidth(row)
            let extra = expands && rows.count == 1 ? max(0, bounds.width - used) / CGFloat(row.count) : 0
            var x = bounds.minX
            let h = rowHeight(row)
            for item in row {
                subviews[item.index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(width: item.size.width + extra, height: h))
                x += item.size.width + extra + spacing
            }
            y += h + spacing
        }
    }
}
