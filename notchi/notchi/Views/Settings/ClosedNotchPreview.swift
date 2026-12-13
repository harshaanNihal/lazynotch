import SwiftUI

/// The closed notch at 0.8 scale with sample data, so Appearance changes show where they land.
/// Composed from the same pieces as the real ears (UsageRingView, GlowPet) and the same geometry as NotchPanelManager.
struct ClosedNotchPreview: View {
    @AppStorage(AppSettings.notchLeftContentKey) private var leftRaw = NotchSlotContent.latest.rawValue
    @AppStorage(AppSettings.notchRightContentKey) private var rightRaw = NotchSlotContent.ring.rawValue
    @AppStorage(AppSettings.usePillOnNotchlessScreensKey) private var usePill = false
    @AppStorage(AppSettings.liveEarsKey) private var liveEars = false
    @AppStorage(AppSettings.isUsageEnabledKey) private var usageOn = false
    @AppStorage(AppSettings.showSpriteWhenIdleKey) private var showSpriteWhenIdle = true
    @AppStorage(AppSettings.showNowPlayingInNotchKey) private var showNowPlaying = true
    @AppStorage(AppSettings.showFocusInNotchKey) private var showFocus = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let scale: CGFloat = 0.8
    private static let sample = EarReadout(sessionId: "preview", name: "my-app", status: .done, now: Date())
    private static let samplePercent = 42

    private var left: NotchSlotContent { NotchSlotContent(rawValue: leftRaw) ?? .latest }
    private var right: NotchSlotContent { NotchSlotContent(rawValue: rightRaw) ?? .ring }

    var body: some View {
        let manager = NotchPanelManager.shared
        let notch = manager.notchSize
        let sideWidth = NotchConstants.sideWidth(notchHeight: notch.height)
        let sideOffset = NotchConstants.earIconOffset(sideWidth: sideWidth)
        let radii = NotchConstants.closedCornerRadii
        let percent = EarLayout.visiblePercent(Self.samplePercent, readoutShowing: liveEars)
        // Each ear grows for its own ring percentage, as the real notch does (`NotchContentView.earLabelGrowth(side:ring:)`).
        let labelGrowth = { (slot: NotchSlotContent) -> CGFloat in
            guard usageOn, slot == .ring || slot == .agenda else { return 0 }
            return EarLayout.labelGrowth(
                count: nil, percent: percent, sideWidth: sideWidth, closedTop: radii.top, closedBottom: radii.bottom,
                spriteOffset: 15, ringOffset: sideOffset, ringHalf: UsageRingView.outerRadius(for: .percentage(Self.samplePercent), percentLabelOutside: true)
            )
        }
        // Mirrors the real notch: a running Focus or playing music replaces the slots (no needs-you here, this is sample data).
        let island = ClosedNotchMode.resolve(
            needsYou: false, focusPhase: FocusTimer.shared.phase, nowPlaying: NowPlayingService.shared.current,
            settings: .init(showNowPlaying: showNowPlaying, showFocus: showFocus)
        )
        let islandGrowth = IslandLayout.growth(for: island, timeWidth: IslandLayout.focusTimeWidth)
        let readoutGrowth = liveEars ? EarLayout.growth(for: Self.sample) : 0
        let leftGrowth = island.isIsland ? islandGrowth : readoutGrowth + labelGrowth(left)
        let rightGrowth = island.isIsland ? islandGrowth : readoutGrowth + labelGrowth(right)
        // The drawn black: the slots' row plus the closed shape's bottom radius each side, as in NotchContentView.
        let width = notch.width - radii.top + sideWidth + radii.bottom * 2 + leftGrowth + rightGrowth
        let isPill = DisplayPolicy.usesPill(hasNotch: manager.screenHasNotch, setting: usePill)

        ZStack {
            if island.isIsland {
                IslandEars(mode: island, growth: islandGrowth, height: notch.height)
            } else {
                HStack(spacing: 0) {
                    slot(left, side: -1, sideWidth: sideWidth, height: notch.height)
                    Color.clear.frame(width: notch.width - 6 - sideWidth)
                    slot(right, side: 1, sideWidth: sideWidth, height: notch.height)
                }
                .offset(x: (leftGrowth - rightGrowth) / 2)
            }
            if liveEars, !island.isIsland { earLines(left: leftGrowth, right: rightGrowth, height: notch.height) }
        }
        .frame(width: width, height: notch.height)
        .background(ThemeStore.shared.resolved.palette.bandBlack)
        .clipShape(shape(isPill))
        // The lines sit where the real notch draws them: outside the band's edge, or inside a pill.
        .overlay {
            if island.isIsland {
                IslandProgressLine(mode: island, shape: shape(isPill), outside: !isPill && manager.screenHasNotch)
            } else if usageOn && (left == .line || right == .line) {
                UsageLineView(content: .percentage(42), shape: shape(isPill), outside: !isPill && manager.screenHasNotch)
            }
        }
        .scaleEffect(Self.scale)
        .frame(width: width * Self.scale, height: notch.height * Self.scale)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        .environment(\.isAnimationPaused, AnimationVisibility.shared.isPaused)
        .modifier(IslandNowPlayingRetain(active: showNowPlaying))
        .animation(animation, value: island)
        .animation(animation, value: leftRaw)
        .animation(animation, value: rightRaw)
        .animation(animation, value: usePill)
        .animation(animation, value: liveEars)
        .animation(animation, value: usageOn)
        .animation(animation, value: showSpriteWhenIdle)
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

    /// The same outline as the real collapsed notch: pill, then the system curve when there is one, else the drawn corners.
    private func shape(_ isPill: Bool) -> AnyShape {
        if isPill { return AnyShape(Capsule(style: .continuous)) }
        if let systemPath = NotchPanelManager.shared.systemNotchPath { return AnyShape(SystemNotchShape(cgPath: systemPath)) }
        let radii = NotchConstants.closedCornerRadii
        return AnyShape(NotchShape(topCornerRadius: radii.top, bottomCornerRadius: radii.bottom))
    }

    @ViewBuilder
    private func slot(_ content: NotchSlotContent, side: CGFloat, sideWidth: CGFloat, height: CGFloat) -> some View {
        Group {
            switch content {
            case .nothing, .line:
                Color.clear
            case .ring, .agenda:
                // With usage off the real ear shows no ring, so the preview shows none either.
                if usageOn {
                    UsageRingView(content: .percentage(Self.samplePercent), percentLabelOutside: true)
                        .overlay {
                            if !liveEars {
                                let text = EarLayout.percentText(Self.samplePercent)
                                EarPercentLabel(percentage: Self.samplePercent)
                                    .offset(x: side * (UsageRingView.outerRadius(for: .percentage(Self.samplePercent), percentLabelOutside: true) + EarLayout.labelGap + EarLayout.labelWidth(text, size: EarLayout.percentSize) / 2))
                            }
                        }
                        .offset(x: side * NotchConstants.earIconOffset(sideWidth: sideWidth))
                }
            case .latest, .claude, .codex, .devin:
                // The sample creature is idle, so "Show ears when no agent is running" off hides it, as the real ear does.
                if showSpriteWhenIdle {
                    GlowPet(mood: .idle, size: 15, glowSpread: 0.22, onBand: true, label: content.displayName)
                        .offset(x: side * 15)
                }
            }
        }
        .frame(width: sideWidth, height: height)
        .id(content)
        .transition(.opacity)
    }

    private func earLines(left: CGFloat, right: CGFloat, height: CGFloat) -> some View {
        let palette = ThemeStore.shared.resolved.palette
        return HStack(spacing: 0) {
            earLine(Self.sample.name, color: palette.bandInkSecondary, width: left, isStatus: false)
            Spacer(minLength: 0)
            earLine(EarLayout.statusWord(.done), color: palette.bandInkSecondary, width: right, isStatus: true)
        }
        .frame(height: height)
        .transition(.opacity)
    }

    /// The name hugs the creature and the status the ring, as in the real ears.
    private func earLine(_ text: String, color: Color, width: CGFloat, isStatus: Bool) -> some View {
        Text(verbatim: text)
            .earText(isStatus: isStatus)
            .foregroundColor(color)
            .lineLimit(1)
            .padding(.leading, isStatus ? EarLayout.innerInset : EarLayout.outerInset)
            .padding(.trailing, isStatus ? EarLayout.outerInset : EarLayout.innerInset)
            .frame(width: width, alignment: isStatus ? .leading : .trailing)
    }
}
