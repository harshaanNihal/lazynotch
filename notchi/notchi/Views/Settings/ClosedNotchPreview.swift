import SwiftUI

/// The closed notch at 0.8 scale with sample data, so Appearance changes show where they land.
/// Composed from the same pieces as the real ears (UsageRingView, GlowPet) and the same geometry as NotchPanelManager.
struct ClosedNotchPreview: View {
    @AppStorage(AppSettings.notchLeftContentKey) private var leftRaw = NotchSlotContent.ring.rawValue
    @AppStorage(AppSettings.notchRightContentKey) private var rightRaw = NotchSlotContent.latest.rawValue
    @AppStorage(AppSettings.usePillOnNotchlessScreensKey) private var usePill = false
    @AppStorage(AppSettings.liveEarsKey) private var liveEars = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let scale: CGFloat = 0.8
    private static let sample = EarReadout(sessionId: "preview", name: "notchi", status: .done, now: Date())
    private static let samplePercent = 42

    private var left: NotchSlotContent { NotchSlotContent(rawValue: leftRaw) ?? .ring }
    private var right: NotchSlotContent { NotchSlotContent(rawValue: rightRaw) ?? .latest }

    var body: some View {
        let manager = NotchPanelManager.shared
        let notch = manager.notchSize
        let sideWidth = max(0, notch.height - 12) + 24
        let sideOffset = sideWidth / 4 + 6
        let labelGrowth = [left, right].contains(where: { $0 == .ring || $0 == .agenda })
            ? EarLayout.labelGrowth(
                count: nil, percent: Self.samplePercent, sideWidth: sideWidth, closedTop: 6, closedBottom: 14,
                spriteOffset: 15, ringOffset: sideOffset, ringHalf: UsageRingView.outerRadius(for: .percentage(Self.samplePercent))
            )
            : 0
        let growth = max(liveEars ? EarLayout.growth(for: Self.sample) : 0, labelGrowth)
        let width = notch.width + sideWidth + NotchPanelManager.earExtraWidth + growth * 2
        let isPill = DisplayPolicy.usesPill(hasNotch: manager.screenHasNotch, setting: usePill)

        ZStack {
            HStack(spacing: 0) {
                slot(left, side: -1, sideWidth: sideWidth, height: notch.height)
                Color.clear.frame(width: notch.width - 6 - sideWidth)
                slot(right, side: 1, sideWidth: sideWidth, height: notch.height)
            }
            if liveEars { earLines(width: EarLayout.growth(for: Self.sample), height: notch.height) }
            if left == .line || right == .line {
                UsageLineView(content: .percentage(42), shape: shape(isPill))
            }
        }
        .frame(width: width, height: notch.height)
        .background(ThemeStore.shared.resolved.palette.bandBlack)
        .clipShape(shape(isPill))
        .scaleEffect(Self.scale)
        .frame(width: width * Self.scale, height: notch.height * Self.scale)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .environment(\.isAnimationPaused, AnimationVisibility.shared.isPaused)
        .animation(animation, value: leftRaw)
        .animation(animation, value: rightRaw)
        .animation(animation, value: usePill)
        .animation(animation, value: liveEars)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Closed notch preview"))
        .accessibilityValue(Text(verbatim: "\(left.displayName), \(right.displayName)"))
    }

    /// Reduce Motion keeps a plain crossfade; the Still style changes instantly.
    private var animation: Animation? {
        let style = ThemeStore.shared.resolved.motion
        if style == .still { return nil }
        return reduceMotion ? .easeInOut(duration: 0.15) : Motion.select(style, reduceMotion: false)
    }

    private func shape(_ isPill: Bool) -> AnyShape {
        isPill ? AnyShape(Capsule(style: .continuous)) : AnyShape(NotchShape(topCornerRadius: 6, bottomCornerRadius: 14))
    }

    @ViewBuilder
    private func slot(_ content: NotchSlotContent, side: CGFloat, sideWidth: CGFloat, height: CGFloat) -> some View {
        Group {
            switch content {
            case .nothing, .line:
                Color.clear
            case .ring, .agenda:
                UsageRingView(content: .percentage(Self.samplePercent), percentLabelOutside: true)
                    .overlay {
                        let text = EarLayout.percentText(Self.samplePercent)
                        EarPercentLabel(percentage: Self.samplePercent)
                            .offset(x: side * (UsageRingView.outerRadius(for: .percentage(Self.samplePercent)) + EarLayout.labelGap + EarLayout.labelWidth(text, size: EarLayout.percentSize) / 2))
                    }
                    .offset(x: side * (sideWidth / 4 + 6), y: -1)
            case .latest, .claude, .codex, .devin:
                GlowPet(mood: .idle, size: 15, glowSpread: 0.22, onBand: true, label: content.displayName)
                    .offset(x: side * 15)
            }
        }
        .frame(width: sideWidth, height: height)
        .id(content)
        .transition(.opacity)
    }

    private func earLines(width: CGFloat, height: CGFloat) -> some View {
        let palette = ThemeStore.shared.resolved.palette
        return HStack(spacing: 0) {
            earLine(Self.sample.name, color: palette.bandInkSecondary, width: width, alignment: .leading)
            Spacer(minLength: 0)
            earLine(EarLayout.statusWord(.done), color: palette.bandInkSecondary, width: width, alignment: .trailing)
        }
        .frame(height: height)
        .transition(.opacity)
    }

    private func earLine(_ text: String, color: Color, width: CGFloat, alignment: Alignment) -> some View {
        Text(verbatim: text)
            .earText(isStatus: alignment == .trailing)
            .foregroundColor(color)
            .lineLimit(1)
            .padding(.leading, alignment == .leading ? EarLayout.outerInset : EarLayout.innerInset)
            .padding(.trailing, alignment == .leading ? EarLayout.innerInset : EarLayout.outerInset)
            .frame(width: width, alignment: alignment)
    }
}
