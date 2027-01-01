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
                    let filledFraction = Double(min(max(percentUsed, 0), 100)) / 100
                    ZStack {
                        if paceFraction <= filledFraction {
                            Rectangle()
                                .fill(NightPalette.ground)
                                .frame(width: 3, height: 5 * panelScale)
                        }
                        Rectangle()
                            .fill(TerminalColors.primaryText.opacity(paceFraction <= filledFraction ? 0.95 : 0.7))
                            .frame(width: 1, height: 9 * panelScale)
                    }
                    .offset(x: geometry.size.width * paceFraction - 1.5)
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
                    Text(UsageMetrics.resetCaption(resetText, isAheadOfPace: display.isAheadOfPace))
                        .panelFont(size: 10) { $0.monospacedDigit() }
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 4)
                Text(UsageMetrics.percentUsedText(display.percentUsed))
                    .panelFont(size: 13, weight: .semibold, tabular: true)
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
            : [UsageMetrics.percentUsedText(display.percentUsed), display.resetText].compactMap { $0 }.joined(separator: ", "))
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
                    .panelFont(size: 10) { $0.monospacedDigit() }
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(UsageMetrics.percentUsedText(display.percentUsed))
                    .panelFont(size: 13, weight: .semibold, tabular: true)
                    .foregroundColor(color)
                    .lineLimit(1)
                    .fixedSize()
                    .contentTransition(.numericText())
                    .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: display.percentUsed)
            }
            UsageProgressBar(percentUsed: display.percentUsed, color: color)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Extra usage"))
        .accessibilityValue([
            UsageMetrics.percentUsedText(display.percentUsed),
            "\(CostStatFormatter.usdTrimmed(display.usedUSD)) / \(CostStatFormatter.usdTrimmed(display.monthlyLimitUSD))",
        ].joined(separator: ", "))
    }
}

struct CodexCreditsRowView: View {
    let remainingUSD: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Extra usage")
                .panelKicker()
            HStack {
                Text(String(localized: "\(CostStatFormatter.usd(remainingUSD)) remaining"))
                    .foregroundColor(TerminalColors.secondaryText)
                Spacer()
            }
            .panelFont(size: 10) { $0.monospacedDigit() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Extra usage"))
        .accessibilityValue(String(localized: "\(CostStatFormatter.usd(remainingUSD)) remaining"))
    }
}
