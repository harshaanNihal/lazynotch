import SwiftUI

/// The art tint for the playing track, decoded once per track.
@MainActor
enum IslandTint {
    private static var cached: (key: String, color: Color)?

    static func color(for snapshot: NowPlayingSnapshot?, fallback: Color? = nil) -> Color {
        let fallback = fallback ?? ThemeStore.shared.resolved.palette.bandInkSecondary
        guard let snapshot, snapshot.artworkData != nil else { return fallback }
        let key = snapshot.trackKey + "|\(snapshot.artworkData?.count ?? 0)"
        if let cached, cached.key == key { return cached.color }
        let color = ArtworkTint.tint(from: snapshot.artworkData, fallback: fallback)
        cached = (key, color)
        return color
    }
}

/// A thin line along the closed band's outline: elapsed for music, remaining for Focus (it drains).
/// Place it inside the band's clip shape, like `UsageLineView`. It updates once a second with no animation.
struct IslandProgressLine: View {
    let mode: ClosedNotchMode
    let shape: AnyShape

    static let lineWidth: CGFloat = 1.5

    /// How far the closed band reaches below the hardware notch while a line runs along its bottom edge. The notch hides
    /// every pixel inside its cutout, and the band is exactly as deep as the notch, so a line on the bottom edge would only
    /// show at the ears. The rim holds the stroke (twice the visible width, centred on the edge) plus a point to spare,
    /// snapped up to whole device pixels so the black stays crisp.
    static func rim(scale: CGFloat) -> CGFloat {
        NSScreen.snappedUp(lineWidth * 2 + 1, scale: scale)
    }

    @Environment(\.isAnimationPaused) private var isAnimationPaused

    /// Nothing moves while music is paused or Focus is not running, so the line stops ticking.
    private var idle: Bool {
        switch mode {
        case .music: !(NowPlayingService.shared.current?.isPlaying ?? false)
        case .focus: if case .running = FocusTimer.shared.phase { false } else { true }
        case .needsYou, .slots: true
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1, paused: idle || isAnimationPaused)) { context in
            let outline = UsageLineOutline(shape: shape)
            let width = Self.lineWidth * 2
            let palette = ThemeStore.shared.resolved.palette
            let (fraction, color) = style(at: context.date, palette: palette)
            ZStack {
                outline.stroke(palette.bandInkSecondary.opacity(0.2), style: StrokeStyle(lineWidth: width, lineCap: .round))
                outline.trim(from: 0, to: fraction)
                    .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round))
            }
            .transaction { $0.animation = nil }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func style(at date: Date, palette: ThemePalette) -> (Double, Color) {
        switch mode {
        case .music:
            let snapshot = NowPlayingService.shared.current
            return (IslandLayout.musicFraction(elapsed: snapshot?.elapsed(at: date), duration: snapshot?.duration),
                    IslandTint.color(for: snapshot).opacity(0.7))
        case .focus:
            let timer = FocusTimer.shared
            return (IslandLayout.focusRemainingFraction(remaining: timer.remaining(at: date), duration: timer.currentDuration),
                    palette.bandAlive)
        case .needsYou, .slots:
            return (0, .clear)
        }
    }
}
