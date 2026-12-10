import SwiftUI

struct UsageProgressBar: View {
    let percentUsed: Int
    let color: Color
    var paceFraction: Double? = nil
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                let barShape = RoundedRectangle(cornerRadius: themedRadius(3), style: .continuous)
                barShape
                    .fill(TerminalColors.subtleBackground)
                barShape
                    .fill(color)
                    .frame(width: geometry.size.width * Double(min(max(percentUsed, 0), 100)) / 100)
                if let paceFraction {
                    Rectangle()
                        .fill(TerminalColors.primaryText.opacity(0.7))
                        .frame(width: 1, height: 9 * panelScale)
                        .offset(x: geometry.size.width * paceFraction - 0.5)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(height: 5 * panelScale)
    }
}

struct UsagePeriodRowView: View {
    let display: UsagePeriodDisplay
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let color = display.isStale
            ? TerminalColors.dimmedText
            : TerminalColors.usageColor(forPercentUsed: display.percentUsed)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(display.title)
                    .panelKicker()
                    .lineLimit(1)
                    .layoutPriority(1)
                if display.isStale {
                    Text("stale data")
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                } else if let resetText = display.resetText {
                    Text(display.isAheadOfPace ? String(localized: "\(resetText) · ahead of pace") : resetText)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                Text("\(display.percentUsed)%")
                    .panelFont(size: 14, weight: .semibold, design: .serif, transform: { $0.monospacedDigit() })
                    .foregroundColor(color)
                    .lineLimit(1)
                    .fixedSize()
                    .contentTransition(.numericText())
                    .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: display.percentUsed)
            }
            UsageProgressBar(percentUsed: display.percentUsed, color: color, paceFraction: display.isStale ? nil : display.paceFraction)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(display.title)
        .accessibilityValue(display.isStale
            ? String(localized: "\(display.percentUsed)%, stale data")
            : [String(localized: "\(display.percentUsed)%"), display.resetText].compactMap { $0 }.joined(separator: ", "))
    }
}

struct DevinNoQuotaPlanRowView: View {
    let planName: String?
    let isStale: Bool

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let planName {
                Text("\(planName) plan")
                    .panelKicker()
                    .lineLimit(1)
                    .layoutPriority(1)
            }
            Group {
                if isStale {
                    Text("stale data")
                } else {
                    Text("No daily or weekly quota")
                }
            }
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.dimmedText)
                .lineLimit(1)
        }
    }
}

struct ExtraUsageRowView: View {
    let display: ExtraUsageDisplay
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let color = TerminalColors.usageColor(forPercentUsed: display.percentUsed)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Extra usage")
                    .panelKicker()
                    .lineLimit(1)
                    .layoutPriority(1)
                Text(verbatim: "\(CostStatFormatter.usdTrimmed(display.usedUSD)) / \(CostStatFormatter.usdTrimmed(display.monthlyLimitUSD))")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("\(display.percentUsed)%")
                    .panelFont(size: 14, weight: .semibold, design: .serif, transform: { $0.monospacedDigit() })
                    .foregroundColor(color)
                    .lineLimit(1)
                    .fixedSize()
                    .contentTransition(.numericText())
                    .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: display.percentUsed)
            }
            UsageProgressBar(percentUsed: display.percentUsed, color: color)
        }
    }
}

struct CodexCreditsRowView: View {
    let remainingUSD: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Extra usage")
                .panelKicker()
            HStack {
                Text(String(localized: "\(CostStatFormatter.usd(remainingUSD)) remaining"))
                    .foregroundColor(TerminalColors.secondaryText)
                Spacer()
            }
            .panelFont(size: 10)
        }
    }
}

/// Quiet text tabs with a sliding underline, the Day page's sub-tab style. `compact` is the smaller range row.
struct UsageTextTabs<Option: Hashable>: View {
    let options: [Option]
    let selection: Binding<Option>
    let name: (Option) -> String
    var compact = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @Namespace private var underline

    var body: some View {
        HStack(spacing: (compact ? 14 : 18) * panelScale) {
            ForEach(options, id: \.self) { option in
                let isSelected = selection.wrappedValue == option
                Button { selection.wrappedValue = option } label: {
                    Text(name(option))
                        .panelFont(size: compact ? 11 : 12, weight: .semibold, design: .rounded)
                        .foregroundColor(isSelected ? NightPalette.ink : TerminalColors.secondaryText)
                        .lineLimit(1)
                        .padding(.vertical, 5 * panelScale)
                        .overlay(alignment: .bottom) {
                            if isSelected {
                                Rectangle()
                                    .fill(NightPalette.ink)
                                    .frame(height: compact ? 1.5 : 2)
                                    .matchedGeometryEffect(id: "underline", in: underline)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel(name(option))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: selection.wrappedValue)
        .accessibilityElement(children: .contain)
    }
}
