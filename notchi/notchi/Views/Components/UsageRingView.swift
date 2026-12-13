import SwiftUI

struct UsageRingView: View {
    let content: NotchContentView.CollapsedRingContent
    var isStale: Bool = false
    /// Names the window the ring shows, e.g. "Claude weekly · 95% · resets Fri 11:09 · in 2d".
    var windowLabel: String?
    /// Where usage would stand at an even pace (0...1); draws a 1pt tick on the track there.
    var paceFraction: Double? = nil
    /// The percentage is drawn beside the ring (`EarPercentLabel`), so the number inside a nearly full ring is dropped.
    var percentLabelOutside = false

    private static let standardDiameter: CGFloat = 15
    private static let standardLineWidth: CGFloat = 3
    private static let criticalDiameter: CGFloat = 20
    private static let criticalLineWidth: CGFloat = 2
    private static let criticalPercentage = 90
    private static let fullPercentage = 100
    private static let valueLabelFontSize: CGFloat = 10

    @State private var drawProgress: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var clampedPercentage: Int {
        switch content {
        case .percentage(let percentage): min(max(percentage, 0), 100)
        case .unlimited: 0
        }
    }

    private var isUnlimited: Bool {
        content == .unlimited
    }

    /// The number inside the ring once it is too full to tell apart by its arc; three digits don't fit.
    var valueLabel: String? {
        guard !percentLabelOutside, case .percentage = content, clampedPercentage >= Self.criticalPercentage else { return nil }
        return clampedPercentage >= Self.fullPercentage ? "!" : String(clampedPercentage)
    }

    /// The ring only grows and thins to make room for its inner number; with the percentage beside it, it keeps its standard size.
    private var isCritical: Bool { valueLabel != nil }

    var diameter: CGFloat { Self.diameter(critical: isCritical) }

    var lineWidth: CGFloat {
        isCritical ? Self.criticalLineWidth : Self.standardLineWidth
    }

    /// The ring's size, so an ear can budget for it before it is drawn.
    static func diameter(for content: NotchContentView.CollapsedRingContent, percentLabelOutside: Bool = false) -> CGFloat {
        guard case .percentage(let percentage) = content, !percentLabelOutside else { return standardDiameter }
        return diameter(critical: percentage >= criticalPercentage)
    }

    /// Half the ring's drawn width, stroke included, so a label can sit clear of it.
    static func outerRadius(for content: NotchContentView.CollapsedRingContent, percentLabelOutside: Bool = false) -> CGFloat {
        guard case .percentage(let percentage) = content, percentage >= criticalPercentage, !percentLabelOutside else { return (standardDiameter + standardLineWidth) / 2 }
        return (criticalDiameter + criticalLineWidth) / 2
    }

    private static func diameter(critical: Bool) -> CGFloat { critical ? criticalDiameter : standardDiameter }

    private var ringColor: Color {
        let base = ThemeStore.shared.resolved.palette.bandUsageColor(forPercentUsed: clampedPercentage)
        return isStale ? base.opacity(0.5) : base
    }

    var body: some View {
        ZStack {
            if isUnlimited {
                Image(systemName: "infinity")
                    .panelIcon(size: diameter * 0.85, weight: .bold)
                    .foregroundStyle(ringColor)
                    .opacity(Double(drawProgress))
            } else {
                UsageRingArc(fraction: Double(drawProgress))
                    .stroke(
                        ringColor.opacity(0.28),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .butt)
                    )
                UsageRingArc(fraction: Double(clampedPercentage) / 100 * Double(drawProgress))
                    .stroke(
                        ringColor,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                if let paceFraction, !isStale {
                    PaceTick(fraction: paceFraction, length: lineWidth + 1)
                        .stroke(ThemeStore.shared.resolved.palette.bandInk, lineWidth: 1)
                        .opacity(Double(drawProgress))
                }
                if let valueLabel {
                    Text(valueLabel)
                        .panelFont(size: Self.valueLabelFontSize, weight: .heavy) { $0.monospacedDigit() }
                        .foregroundStyle(ringColor)
                        .opacity(Double(drawProgress))
                        .contentTransition(.numericText())
                }
            }
        }
        .frame(width: isUnlimited ? nil : diameter, height: diameter)
        .fixedSize()
        .onAppear {
            withAnimation(Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) { drawProgress = 1 }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: clampedPercentage)
        .help(accessibilityText)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let base = windowLabel
            ?? (isUnlimited ? String(localized: "No spending cap") : String(localized: "\(clampedPercentage)% of usage limit used"))
        // Stale is also said in words: the faded stroke alone does not tell a sighted user the number is old.
        if isStale && !isUnlimited { return String(localized: "\(base) (out of date)") }
        guard !isUnlimited, UsageMetrics.isAheadOfPace(percentUsed: clampedPercentage, paceFraction: paceFraction) else { return base }
        return String(localized: "\(base) · on pace to run out early")
    }
}

private struct UsageRingArc: Shape {
    var fraction: Double

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(-90),
            endAngle: .degrees(-90 + 360 * fraction),
            clockwise: false
        )
        return path
    }
}

/// A radial hairline across the ring's track at `fraction` of the way round.
private struct PaceTick: Shape {
    let fraction: Double
    let length: CGFloat

    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        let angle = (-90 + 360 * min(max(fraction, 0), 1)) * .pi / 180
        let direction = CGPoint(x: cos(angle), y: sin(angle))
        var path = Path()
        path.move(to: CGPoint(x: rect.midX + direction.x * (radius - length / 2), y: rect.midY + direction.y * (radius - length / 2)))
        path.addLine(to: CGPoint(x: rect.midX + direction.x * (radius + length / 2), y: rect.midY + direction.y * (radius + length / 2)))
        return path
    }
}

#Preview {
    HStack(spacing: 12) {
        UsageRingView(content: .percentage(25))
        UsageRingView(content: .percentage(65), paceFraction: 0.4)
        UsageRingView(content: .percentage(95))
        UsageRingView(content: .percentage(100))
        UsageRingView(content: .unlimited)
        UsageRingView(content: .unlimited, isStale: true)
    }
    .padding()
    .background(Color.black)
}
