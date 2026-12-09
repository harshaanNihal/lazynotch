import SwiftUI

struct UsageRingView: View {
    let content: NotchContentView.CollapsedRingContent
    var isStale: Bool = false
    /// Names the window the ring shows, e.g. "Claude weekly · 95% · resets Fri 11:09 · in 2d".
    var windowLabel: String?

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
        guard case .percentage = content, clampedPercentage >= Self.criticalPercentage else { return nil }
        return clampedPercentage >= Self.fullPercentage ? "!" : String(clampedPercentage)
    }

    var diameter: CGFloat {
        valueLabel == nil ? Self.standardDiameter : Self.criticalDiameter
    }

    var lineWidth: CGFloat {
        valueLabel == nil ? Self.standardLineWidth : Self.criticalLineWidth
    }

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
                if let valueLabel {
                    Text(valueLabel)
                        .panelFont(size: Self.valueLabelFontSize, weight: .bold) { $0.monospacedDigit() }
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
        if let windowLabel { return windowLabel }
        return isUnlimited ? String(localized: "No spending cap") : String(localized: "\(clampedPercentage)% of usage limit used")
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

#Preview {
    HStack(spacing: 12) {
        UsageRingView(content: .percentage(25))
        UsageRingView(content: .percentage(65))
        UsageRingView(content: .percentage(95))
        UsageRingView(content: .percentage(100))
        UsageRingView(content: .unlimited)
        UsageRingView(content: .unlimited, isStale: true)
    }
    .padding()
    .background(Color.black)
}
