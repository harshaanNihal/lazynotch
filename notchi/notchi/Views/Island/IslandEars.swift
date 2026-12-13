import SwiftUI

/// The closed notch's "Dynamic Island" ears: album art and bars for music, the Focus creature and countdown for Focus.
/// It fills the width the closed notch gains (`growth` each side), like the Live Ears lines.
struct IslandEars: View {
    let mode: ClosedNotchMode
    let growth: CGFloat
    let height: CGFloat
    /// A done or failed agent that leads the island: its creature replaces the art slot for the readout's dwell.
    var agent: IslandAgent?
    var onOpenAgent: (String) -> Void = { _ in }

    var body: some View {
        HStack(spacing: 0) {
            switch mode {
            case .music: MusicEars(growth: growth, agent: agent, onOpenAgent: onOpenAgent)
            case .focus: FocusEars(growth: growth, agent: agent, onOpenAgent: onOpenAgent)
            case .needsYou, .slots: EmptyView()
            }
        }
        // The drawn band reaches a few points past the growth, so the ears sit in from its rounded edge.
        .padding(.horizontal, 8)
        .frame(height: height)
        .transition(.opacity)
    }
}

/// The creature that takes an island's art slot while an agent's done or failed readout runs.
struct IslandAgent: Equatable {
    let sprite: NotchContentView.HeaderSpriteContent
    let sessionId: String
    /// VoiceOver: "my-app, done".
    let label: String
}

/// The creature tile: same 16pt slot as the art, so the island keeps its size. A click opens that agent, not the player.
private struct IslandAgentTile: View {
    let agent: IslandAgent
    let onOpen: (String) -> Void

    var body: some View {
        let sprite = agent.sprite
        GlowPet(
            mood: PetMood(task: sprite.state.task, isProcessing: sprite.isProcessing),
            size: 15, glowSpread: 0.22, onBand: true,
            label: sprite.label, labelNumber: sprite.labelNumber, waitingSince: sprite.waitingSince,
            mascotSlot: sprite.provider.map(MascotSlot.init), emotion: sprite.emotion,
            compacting: sprite.state.task == .compacting
        )
        .frame(width: 16, height: 16)
        .contentShape(Rectangle())
        .onTapGesture { onOpen(agent.sessionId) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(agent.label)
        .accessibilityHint(String(localized: "Opens the session"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onOpen(agent.sessionId) }
    }
}

private struct MusicEars: View {
    let growth: CGFloat
    var agent: IslandAgent?
    var onOpenAgent: (String) -> Void

    var body: some View {
        let snapshot = NowPlayingService.shared.current
        let tint = IslandTint.color(for: snapshot)
        Group {
            Group {
                if let agent { IslandAgentTile(agent: agent, onOpen: onOpenAgent).transition(.opacity) } else { art(snapshot).transition(.opacity) }
            }
            .frame(width: growth)
            Spacer(minLength: 0)
            SynthVisualizer(barCount: 5, tint: tint, isPlaying: snapshot?.isPlaying ?? false, seed: SynthVisualizer.seed(for: snapshot?.trackKey ?? ""), spacing: 1.5, framesPerSecond: 8)
                .frame(width: 13, height: 11)
                .frame(width: growth)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(snapshot.map { IslandLayout.nowPlayingLabel(title: $0.title, artist: $0.artist) } ?? "")
    }

    @ViewBuilder
    private func art(_ snapshot: NowPlayingSnapshot?) -> some View {
        let shape = RoundedRectangle(cornerRadius: 3.5, style: .continuous)
        if let image = ArtworkCache.shared.image(for: snapshot, points: 16) {
            Image(nsImage: image).resizable().interpolation(.high).scaledToFill().frame(width: 16, height: 16).clipShape(shape)
        } else {
            shape.fill(ThemeStore.shared.resolved.palette.bandInkSecondary.opacity(0.35)).frame(width: 16, height: 16)
        }
    }
}

private struct FocusEars: View {
    let growth: CGFloat
    var agent: IslandAgent?
    var onOpenAgent: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    var body: some View {
        let isRunning: Bool = if case .running = FocusTimer.shared.phase { true } else { false }
        return TimelineView(.animation(minimumInterval: 1, paused: !isRunning || isAnimationPaused)) { context in
            let timer = FocusTimer.shared
            let remaining = timer.remaining(at: context.date)
            let running: Bool = if case .running = timer.phase { true } else { false }
            let palette = ThemeStore.shared.resolved.palette
            let stepped = reduceMotion || ThemeStore.shared.resolved.motion == .still
            let level = FocusCreature.glowLevel(elapsed: timer.currentDuration - remaining, duration: timer.currentDuration, stepped: stepped)
            let mood: PetMood = running ? FocusCreature.mood(phase: timer.phase, remaining: remaining) : .asleep
            HStack(spacing: 0) {
                Group {
                    if let agent {
                        IslandAgentTile(agent: agent, onOpen: onOpenAgent).transition(.opacity)
                    } else {
                        GlowPet(mood: mood, size: 15, glowSpread: 0.22, onBand: true, theme: timer.currentKind == .focus ? Self.dozingTheme : nil, revealRank: 0)
                            .environment(\.glowReveal, FocusCreature.revealProgress(forGlow: level))
                            .environment(\.isAnimationPaused, isAnimationPaused || !running)
                            .transition(.opacity)
                    }
                }
                .frame(width: growth)
                Spacer(minLength: 0)
                Text(IslandLayout.time(remaining))
                    .panelFont(size: EarLayout.textSize, weight: .semibold) { $0.monospacedDigit() }
                    .foregroundColor(running ? palette.bandAlive : palette.bandInkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(width: growth)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(running
                ? String(localized: "Focus, \(IslandLayout.minutesLeft(remaining)) left")
                : String(localized: "Focus paused, \(IslandLayout.minutesLeft(remaining)) remaining"))
        }
    }

    /// The live theme with the resting colour set to the alive one, so the creature keeps its lime as its eyes close.
    private static var dozingTheme: ResolvedTheme {
        var theme = ThemeStore.shared.resolved
        theme.palette.inkDim = theme.palette.aliveFill
        return theme
    }
}

/// Keeps `NowPlayingService` running only while it is needed to decide the closed notch's mode.
struct IslandNowPlayingRetain: ViewModifier {
    let active: Bool
    @State private var retained = false

    func body(content: Content) -> some View {
        content
            .onChange(of: active, initial: true) { _, wanted in set(wanted) }
            .onDisappear { set(false) }
    }

    private func set(_ wanted: Bool) {
        guard wanted != retained else { return }
        retained = wanted
        if wanted { NowPlayingService.shared.retain() } else { NowPlayingService.shared.release() }
    }
}

/// The one hook the closed notch needs: report the island's growth and hold Now Playing only while it can matter.
struct IslandHooks: ViewModifier {
    let growth: CGFloat
    let wantsNowPlaying: Bool
    let mode: ClosedNotchMode
    let isIsland: Bool
    let onIslandOpen: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: mode, initial: true) { _, new in NotchPanelManager.shared.setClosedMode(new) }
            .onChange(of: mode == .needsYou) { _, needsYou in NotchPanelManager.shared.applyNeedsYou(needsYou) }
            .onChange(of: isIsland) { _, island in if island { onIslandOpen() } }
            .onChange(of: growth, initial: true) { _, new in NotchPanelManager.shared.setIslandGrowth(new) }
            .modifier(IslandNowPlayingRetain(active: wantsNowPlaying))
    }
}
