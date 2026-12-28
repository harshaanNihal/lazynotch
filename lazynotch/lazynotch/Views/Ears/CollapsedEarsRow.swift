import SwiftUI

/// Where a 15pt mascot stands in the closed-notch band so its taller art stays whole.
struct EarArtFit: ViewModifier {
    let shift: CGFloat
    let scale: CGFloat

    static let size: CGFloat = 15
    static let margin: CGFloat = 2

    /// The feet sit about 6pt under the band's middle; the art may rise to `margin` from the top and the feet drop to `margin` from the bottom.
    static func make(overhang: CGFloat, bandHeight: CGFloat) -> EarArtFit {
        guard overhang > 0 else { return EarArtFit(shift: 0, scale: 1) }
        let art = size + overhang
        let feet = bandHeight / 2 + 6
        let room = bandHeight - 2 * margin
        let scale = min(1, room / art)
        let top = feet - art * scale
        let shift = max(0, min(margin - top, bandHeight - margin - feet))
        return EarArtFit(shift: shift, scale: scale)
    }

    func body(content: Content) -> some View {
        content.scaleEffect(scale, anchor: .bottom).offset(y: shift)
    }
}

enum HeaderSpriteFadeTiming {
    // Must outlast the header sprite fade-out (0.05s delay + 0.14s duration) before pausing timelines.
    static let expandSettleDelay: Duration = .milliseconds(220)
    static let headerSpriteFadeOutDelay = 0.05
    static let headerSpriteFadeOutDuration = 0.14
    static let headerSpriteFadeInDuration = 0.16
}

/// The plain values the collapsed row lays itself out from.
struct EarRowLayout {
    var notchSize: CGSize
    var screenHasNotch: Bool
    var panelScale: CGFloat
    var left: NotchSlotContent
    var right: NotchSlotContent
    var isExpanded: Bool
    var isCollapsedHovered: Bool
    var isStill: Bool
    var motionOff: Bool
    /// The width of the island player or alert card hanging under the band; nil while neither shows.
    var hungWidth: CGFloat?
    var isCompactIdle: Bool
    /// The island ears are drawn over the whole band and the slots step aside.
    var showsIslandEars: Bool
    /// A creature on the left and the needs-you count on the right: no names or words.
    var isQuiet = false
    var compactContentWidth: CGFloat
    /// How much narrower an empty side's slot is drawn (`NotchPanelManager.emptyEarShrink`); zero when it shows something.
    var leftShrink: CGFloat = 0
    var rightShrink: CGFloat = 0
    /// The faded-out header sprite stays in the tree, so its timelines are paused once the panel has settled open.
    var headerSpritesPaused: Bool
}

/// The closed notch's header row: the left slot, the gap for the camera, the right slot.
struct CollapsedEarsRow: View {
    @AppStorage(AppSettings.showDaySectionKey) private var dayOn = false
    typealias Side = EarModel.Side

    let ears: EarModel
    let ring: EarRingModel
    let layout: EarRowLayout
    let onOpenSprite: (Side) -> Void
    let onOpenUsage: () -> Void

    private var sideWidth: CGFloat { NotchConstants.sideWidth(notchHeight: layout.notchSize.height) }
    private var closed: (top: CGFloat, bottom: CGFloat) { NotchConstants.closedCornerRadii }
    private var isHovering: Bool { !layout.isExpanded && layout.isCollapsedHovered }
    private var countSide: Side? { ears.countSide }
    /// The roll call hangs off the right ear's creature, or the left's when the right shows none.
    private var rollCallSide: Side { ears.rollCallSide }

    private var spriteVisibilityAnimation: Animation? {
        if layout.isStill { return nil }
        return layout.isExpanded
            ? .easeOut(duration: HeaderSpriteFadeTiming.headerSpriteFadeOutDuration).delay(HeaderSpriteFadeTiming.headerSpriteFadeOutDelay)
            : .easeOut(duration: HeaderSpriteFadeTiming.headerSpriteFadeInDuration)
    }

    private var spriteScale: CGFloat {
        let hoverScale: CGFloat = !layout.motionOff && isHovering ? 1.08 : 1
        return hoverScale * NotchContentView.headerSpriteFitScale(
            notchHeight: layout.notchSize.height,
            screenHasNotch: layout.screenHasNotch
        )
    }

    private var spriteOffsetMagnitude: CGFloat {
        let baseOffset: CGFloat = 15
        guard !layout.motionOff, isHovering else { return baseOffset }
        return baseOffset + 6
    }

    private func ringOffsetX(side: Side) -> CGFloat {
        var magnitude = NotchConstants.earIconOffset(sideWidth: sideWidth)
        if !layout.motionOff, isHovering {
            magnitude += 6
        }
        return side == .left ? -magnitude : magnitude
    }

    private func spriteOffsetX(side: Side) -> CGFloat {
        side == .left ? -spriteOffsetMagnitude : spriteOffsetMagnitude
    }

    /// The widest focus or meeting label that stays inside the black: the label is centred on the slot and shifted out by 17pt,
    /// so its outer half has the shape's side inset plus the slot's outer half, less that shift and a 7pt margin (measured against the drawn shape).
    private var agendaFitWidth: CGFloat {
        2 * max(0, closed.bottom + sideWidth / 2 - spriteOffsetMagnitude - 2 - 7)
    }

    var body: some View {
        if let hungWidth = layout.hungWidth {
            Color.clear.frame(width: hungWidth * layout.panelScale - NotchConstants.openedCornerRadii.top * 2)
        } else if layout.isCompactIdle {
            Color.clear
                .frame(width: layout.compactContentWidth)
        } else if layout.showsIslandEars {
            // The island ears are drawn over the whole band; the slots step aside.
            Color.clear.frame(width: layout.notchSize.width - closed.top + sideWidth)
        } else {
            HStack(spacing: 0) {
                if layout.leftShrink > 0 { Color.clear.frame(width: sideWidth - layout.leftShrink) } else { slotView(layout.left, side: .left) }

                Color.clear
                    .frame(width: layout.notchSize.width - closed.top - sideWidth)

                if layout.rightShrink > 0 { Color.clear.frame(width: sideWidth - layout.rightShrink) } else { slotView(layout.right, side: .right) }
            }
        }
    }

    @ViewBuilder
    private func slotView(_ content: NotchSlotContent, side: Side) -> some View {
        if layout.isQuiet && side == .right {
            quietCount
        } else if layout.isQuiet && ears.left == nil {
            spriteSlot(content: NotchContentView.HeaderSpriteContent(state: .idle), side: side)
        } else if layout.isQuiet {
            creatureSlot(side: side)
        } else if side == .left && ears.leftIsTemporary {
            // D1: neither slot shows an agent, so the waiting one stands in on the left until it is answered.
            creatureSlot(side: side)
        } else if side == .left && ears.showsSetupPlaceholder {
            // Before setup finishes there are no agents yet: show a resting creature so the notch isn't empty.
            spriteSlot(content: NotchContentView.HeaderSpriteContent(state: .idle), side: side)
        } else {
            slotContentView(content, side: side)
        }
    }

    @ViewBuilder
    private func slotContentView(_ content: NotchSlotContent, side: Side) -> some View {
        switch content {
        case .nothing, .line:
            Color.clear.frame(width: sideWidth)
        case .ring:
            ringSlot(side: side)
        case .agenda where !dayOn:
            // The agenda ear is Day's: without Day the slot shows the ring, and Day's planner is never read.
            ringSlot(side: side)
        case .agenda:
            // Two points further out than the creature: the visible ear is centred there, so the label sits wholly in the black.
            AgendaEar(
                fallback: ringSlot(side: side),
                labelOffset: spriteOffsetX(side: side) + (side == .left ? -2 : 2),
                fitWidth: agendaFitWidth,
                isHidden: layout.isExpanded,
                fadeAnimation: spriteVisibilityAnimation
            )
                .frame(width: sideWidth)
        case .latest, .claude, .codex, .devin:
            creatureSlot(side: side)
        case .others:
            othersSlot(side: side)
        }
    }

    private var quietCount: some View {
        ZStack {
            Color.clear
            if ears.needsYouCount > 0 {
                EarCountLabel(count: ears.needsYouCount).offset(x: ringOffsetX(side: .right))
            }
        }
        .frame(width: sideWidth)
        .opacity(layout.isExpanded ? 0 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ears.needsYouCount == 1 ? String(localized: "1 agent needs you") : String(localized: "\(ears.needsYouCount) agents need you"))
        .accessibilityHidden(ears.needsYouCount == 0)
    }

    /// Up to four of the other agents, two by two. One target for the panel: each is too small to aim at.
    private func othersSlot(side: Side) -> some View {
        EarAgentGrid(pets: ears.others.map { other in
            GlowPet(
                mood: PetMood(task: other.state.task, isProcessing: other.isProcessing), size: EarAgentGrid.petSize,
                glowSpread: 0.1, onBand: true, label: other.label, labelNumber: other.labelNumber,
                mascotSlot: other.provider.map(MascotSlot.init), emotion: other.emotion,
                compacting: other.state.task == .compacting
            )
        })
        .offset(x: ringOffsetX(side: side) + (side == .left ? -EarAgentGrid.shift : EarAgentGrid.shift))
        .frame(width: sideWidth)
        .opacity(layout.isExpanded ? 0 : 1)
        .animation(spriteVisibilityAnimation, value: layout.isExpanded)
        .environment(\.isAnimationPaused, layout.headerSpritesPaused)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(NotchContentView.fleetSummary(ears.rollCallMoods) ?? "")
        .accessibilityHidden(ears.others.isEmpty)
    }

    private func creatureSlot(side: Side) -> some View {
        spriteSlot(content: sprite(side: side), side: side)
            .simultaneousGesture(collapsedSpriteGesture(side: side))
            .quietDip()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spriteAccessibilityLabel(side: side))
            .accessibilityHint(String(localized: "Opens lazyNotch"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onOpenSprite(side) }
    }

    private func sprite(side: Side) -> NotchContentView.HeaderSpriteContent? { side == .left ? ears.left : ears.right }

    /// The first ear that holds a creature carries the broken-hook signal, wherever the creature sits.
    private var brokenHookSide: Side { layout.left.isSprite ? .left : .right }

    func spriteAccessibilityLabel(side: Side) -> String {
        guard let sprite = sprite(side: side) else { return String(localized: "lazyNotch") }
        let mood = PetMood(task: sprite.state.task, isProcessing: sprite.isProcessing)
        var parts = [[layout.isQuiet ? nil : sprite.label, mood.label, sprite.unseen.map(UnseenMark.accessibilityLabel)].compactMap { $0 }.joined(separator: ", ")]
        if ears.needsYouCount > 1 {
            parts.append(String(localized: "\(ears.needsYouCount) agents need you"))
        }
        if !layout.isQuiet, side == rollCallSide, let others = NotchContentView.fleetSummary(ears.rollCallMoods) {
            parts.append(others)
        }
        if side == brokenHookSide, ears.needsYouCount == 0, HookHealthService.shared.hasBrokenProvider {
            parts.append(String(localized: "a hook needs repair"))
        }
        return parts.joined(separator: ", ")
    }

    private func collapsedSpriteGesture(side: Side) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onEnded { if $0.isClick { onOpenSprite(side) } }
    }

    @ViewBuilder
    private func ringSlot(side: Side) -> some View {
        if let content = ring.content {
            UsageRingView(content: content, isStale: ring.isStale, windowLabel: ring.windowTooltip, paceFraction: ring.paceFraction, percentLabelOutside: true)
                .overlay { ringPercentLabel(side: side) }
                .opacity(layout.isExpanded ? 0 : (ring.isDimmed ? EarRingModel.dimmedOpacity : 1))
                .animation(spriteVisibilityAnimation, value: layout.isExpanded)
                .animation(spriteVisibilityAnimation, value: ring.isDimmed)
                .frame(width: sideWidth)
                .contentShape(Rectangle())
                .simultaneousGesture(
                    DragGesture(minimumDistance: 0)
                        .onEnded { if $0.isClick { onOpenUsage() } }
                )
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(String(localized: "Opens usage"))
                .accessibilityAction { onOpenUsage() }
                .scaleEffect(spriteScale, anchor: .bottom)
                .offset(x: ringOffsetX(side: side))
        } else {
            Color.clear.frame(width: sideWidth)
        }
    }

    /// The percentage sits just outside the ring, where `EarLayout.labelGrowth` reserved room for it.
    @ViewBuilder
    private func ringPercentLabel(side: Side) -> some View {
        if let text = ring.label, let content = ring.content {
            let distance = UsageRingView.outerRadius(for: content, percentLabelOutside: true) + EarLayout.labelGap + EarLayout.labelWidth(text, size: EarLayout.percentSize) / 2
            // The label sits on grown black outside the ring's own hit area, so it takes the click itself.
            EarPercentLabel(text: text)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
                .onTapGesture { onOpenUsage() }
                .offset(x: side == .left ? -distance : distance)
        }
    }

    @ViewBuilder
    private func spriteSlot(content: NotchContentView.HeaderSpriteContent?, side: Side) -> some View {
        if let content {
            let showBrokenHookDot = side == brokenHookSide && ears.needsYouCount == 0 && HookHealthService.shared.hasBrokenProvider
            GlowPet(
                mood: PetMood(task: content.state.task, isProcessing: content.isProcessing),
                size: 15,
                needsYouCount: side == countSide || layout.isQuiet ? 1 : ears.needsYouCount,
                glowSpread: 0.22,
                onBand: true,
                label: layout.isQuiet ? nil : content.label,
                labelNumber: layout.isQuiet ? nil : content.labelNumber,
                waitingSince: content.waitingSince,
                mascotSlot: content.provider.map(MascotSlot.init),
                emotion: content.emotion,
                compacting: content.state.task == .compacting
            )
            .background {
                if side == rollCallSide && !layout.isQuiet {
                    RollCallDots(
                        moods: ears.rollCallMoods,
                        unseen: ears.rollCallUnseen,
                        isShown: ears.rollCallShown > 0,
                        direction: side == .right ? 1 : -1,
                        extraOffset: MascotSettings.shared.earSpread(provider: content.provider, size: 15)
                    )
                }
            }
            .overlay(alignment: .topTrailing) {
                if let unseen = content.unseen {
                    let palette = ThemeStore.shared.resolved.palette
                    UnseenMark(finish: unseen, color: unseen == .failed ? palette.bandFault : palette.bandInkSecondary)
                        .offset(x: 2, y: -1)
                }
            }
            .overlay(alignment: .topLeading) {
                if showBrokenHookDot {
                    Circle()
                        .fill(ThemeStore.shared.resolved.palette.bandFault)
                        .frame(width: 5, height: 5)
                        .accessibilityHidden(true)
                }
            }
            .modifier(earArtFit(for: content))
            .overlay { countLabel(side: side) }
            .offset(x: spriteOffsetX(side: side) + countShift(side: side))
            .frame(width: sideWidth)
            .opacity(layout.isExpanded ? 0 : 1)
            .animation(spriteVisibilityAnimation, value: layout.isExpanded)
            .environment(\.isAnimationPaused, layout.headerSpritesPaused)
        } else {
            Color.clear.frame(width: sideWidth)
        }
    }

    /// With a count beside it, the mascot steps outward and the count takes the spot it left.
    private func countShift(side: Side) -> CGFloat {
        guard side == countSide, !layout.isQuiet else { return 0 }
        let shift = EarLayout.countShift(ears.needsYouCount)
        return side == .left ? -shift : shift
    }

    @ViewBuilder
    private func countLabel(side: Side) -> some View {
        if side == countSide && !layout.isQuiet {
            let distance = 7.5 + EarLayout.labelGap + EarLayout.labelWidth(String(ears.needsYouCount), size: EarLayout.countSize) / 2
            EarCountLabel(count: ears.needsYouCount).offset(x: side == .left ? distance : -distance)
        }
    }

    /// Keeps a mascot's bubble ("...", "!", "z") inside the band: the art rises above its 15pt square, so the creature
    /// stands lower in the ear, and shrinks only when the band is too short to hold all of it.
    private func earArtFit(for content: NotchContentView.HeaderSpriteContent) -> EarArtFit {
        let mood = PetMood(task: content.state.task, isProcessing: content.isProcessing)
        guard case .mascot(let kind) = MascotSettings.shared.choice(for: content.provider.map(MascotSlot.init), inNotch: true) else {
            return EarArtFit(shift: 0, scale: 1)
        }
        let over = MascotView.overhang(kind: kind, mood: mood, size: 15, emotion: content.emotion, compacting: content.state.task == .compacting)
        return EarArtFit.make(overhang: over, bandHeight: layout.notchSize.height)
    }
}

/// Up to four small creatures, two by two.
struct EarAgentGrid: View {
    static let petSize: CGFloat = 10
    static let width: CGFloat = 28
    /// Wider than the ring it stands in for, so it sits this much further out to clear the camera.
    static let shift: CGFloat = 3
    let pets: [GlowPet]

    var body: some View {
        VStack(spacing: 3) {
            ForEach(Array(stride(from: 0, to: min(pets.count, 4), by: 2)), id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(row..<min(row + 2, pets.count), id: \.self) { pets[$0].frame(width: 12, height: 11) }
                }
            }
        }
    }
}
