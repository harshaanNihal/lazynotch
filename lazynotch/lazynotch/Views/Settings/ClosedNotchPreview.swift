import SwiftUI

/// The closed notch at 0.8 scale with sample data, so Appearance changes show where they land.
/// Composed from the same pieces as the real ears (UsageRingView, GlowPet) and the same geometry as NotchPanelManager.
struct ClosedNotchPreview: View {
    /// Optional explicit notch size (for offscreen previews); nil reads `NotchPanelManager.shared.notchSize`.
    var previewNotchSize: CGSize? = nil

    /// Fallback used when `NotchPanelManager.shared.notchSize` has not been measured yet (e.g. headless test hosts).
    static let defaultPreviewNotchSize = CGSize(width: NSScreen.nonNotchWidth, height: ThemePalette.defaultBandHeight)

    @AppStorage(AppSettings.notchLeftContentKey) private var leftRaw = NotchSlotContent.latest.rawValue
    @AppStorage(AppSettings.notchRightContentKey) private var rightRaw = NotchSlotContent.ring.rawValue
    @AppStorage(AppSettings.usePillOnNotchlessScreensKey) private var usePill = false
    @AppStorage(AppSettings.isUsageEnabledKey) private var claudeUsageOn = false
    @AppStorage(AppSettings.showSpriteWhenIdleKey) private var showSpriteWhenIdle = true
    @AppStorage(AppSettings.showNowPlayingInNotchKey) private var showNowPlaying = true
    @AppStorage(AppSettings.showFocusInNotchKey) private var showFocus = true
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let scale: CGFloat = 0.8
    private static let samplePercent = 42

    private var left: NotchSlotContent { NotchSlotContent(rawValue: leftRaw) ?? .latest }
    private var right: NotchSlotContent { NotchSlotContent(rawValue: rightRaw) ?? .ring }

    /// The real ring also shows for Codex or Devin usage alone.
    private var usageOn: Bool {
        claudeUsageOn || UsageWindow.tightest(defaultClaude: .shared, codex: .shared, devin: .shared, preferring: .claude) != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            notch
            if let caption = islandCaption {
                Text(caption)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 4)
            }
        }
    }

    /// Mirrors the real notch: a running Focus or playing music replaces the slots (no needs-you here, this is sample data).
    private var island: ClosedNotchMode {
        ClosedNotchMode.resolve(
            needsYou: false,
            focusPhase: ExtensionID.day.isOn() ? FocusTimer.shared.phase : .idle,
            nowPlaying: ExtensionID.music.isOn() ? NowPlayingService.shared.current : nil,
            settings: .init(showNowPlaying: showNowPlaying, showFocus: showFocus)
        )
    }

    private var islandCaption: LocalizedStringKey? {
        switch island {
        case .music: "Music is playing, so the notch shows it. These slots return when it stops."
        case .focus: "A Focus session is running, so the notch shows it. These slots return when it ends."
        case .needsYou, .slots: nil
        }
    }

    @ViewBuilder
    private var notch: some View {
        let island = self.island
        let manager = NotchPanelManager.shared
        let measured = manager.notchSize
        let notch: CGSize = if let previewNotchSize {
            previewNotchSize
        } else if measured.width > 0 && measured.height > 0 {
            measured
        } else {
            Self.defaultPreviewNotchSize
        }
        let sideWidth = NotchConstants.sideWidth(notchHeight: notch.height)
        let sideOffset = NotchConstants.earIconOffset(sideWidth: sideWidth)
        let radii = NotchConstants.closedCornerRadii
        let percent = EarLayout.visiblePercent(Self.samplePercent, readoutShowing: false)
        // Each ear grows for its own ring percentage, as the real notch does (`NotchContentView.earLabelGrowth(side:ring:)`).
        let labelGrowth = { (slot: NotchSlotContent) -> CGFloat in
            guard usageOn, slot == .ring || slot == .agenda else { return 0 }
            return EarLayout.labelGrowth(
                count: nil, percentText: percent.map(EarLayout.percentText), sideWidth: sideWidth, closedTop: radii.top, closedBottom: radii.bottom,
                spriteOffset: 15, ringOffset: sideOffset, ringHalf: UsageRingView.outerRadius(for: .percentage(Self.samplePercent), percentLabelOutside: true)
            )
        }
        let islandGrowth = IslandLayout.growth(for: island, timeWidth: IslandLayout.focusTimeWidth)
        // Live Ears' readout lines are a moment, not a state: the preview shows the resting notch (Alerts › Preview plays one).
        let leftGrowth = island.isIsland ? islandGrowth : labelGrowth(left)
        let rightGrowth = island.isIsland ? islandGrowth : labelGrowth(right)
        // The drawn black: the slots' row plus the closed shape's bottom radius each side, as in NotchContentView.
        let width = notch.width - radii.top + sideWidth + radii.bottom * 2 + leftGrowth + rightGrowth
        let isPill = DisplayPolicy.usesPill(hasNotch: manager.screenHasNotch, setting: usePill)

        ZStack {
            if island.isIsland {
                IslandEars(mode: island, growth: islandGrowth, height: notch.height)
            } else {
                HStack(spacing: 0) {
                    slot(left, side: -1, sideWidth: sideWidth, height: notch.height)
                    Color.clear.frame(width: notch.width - radii.top - sideWidth)
                    slot(right, side: 1, sideWidth: sideWidth, height: notch.height)
                }
                .offset(x: (leftGrowth - rightGrowth) / 2)
            }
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
        .environment(\.isAnimationPaused, isAnimationPaused || AnimationVisibility.shared.isPaused)
        .modifier(IslandNowPlayingRetain(active: showNowPlaying))
        .animation(animation, value: island)
        .animation(animation, value: leftRaw)
        .animation(animation, value: rightRaw)
        .animation(animation, value: usePill)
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
                            let text = EarLayout.percentText(Self.samplePercent)
                            EarPercentLabel(text: text)
                                .offset(x: side * (UsageRingView.outerRadius(for: .percentage(Self.samplePercent), percentLabelOutside: true) + EarLayout.labelGap + EarLayout.labelWidth(text, size: EarLayout.percentSize) / 2))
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
}
