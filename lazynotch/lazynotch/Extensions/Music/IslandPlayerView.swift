import SwiftUI

/// The compact player the closed notch grows into on a direct click while music shows.
/// It sits below the notch row; the art and bars reach up beside the hardware notch.
struct IslandPlayerView: View {
    let scale: CGFloat

    @State private var dragFraction: Double?
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var service: NowPlayingService { NowPlayingService.shared }

    var body: some View {
        let snapshot = service.current
        let palette = ThemeStore.shared.resolved.palette
        let tint = IslandTint.color(for: snapshot)
        // Rows: art + title + bars, then the scrubber, then Open Fleet + transport + Open Music.
        // The art reaches up beside the hardware notch; the words start just below it, where they can be seen.
        VStack(spacing: 5) {
            HStack(alignment: .top, spacing: 12) {
                art(snapshot, palette: palette)
                    // Same inset as the scrubber's time, which leaves as much room again before the notch.
                    .padding(.leading, 10)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: snapshot?.title ?? "")
                        .panelFont(size: 13, weight: .semibold)
                        .foregroundColor(palette.bandInk)
                        .lineLimit(1).truncationMode(.tail)
                    lyricOrArtist(snapshot, palette: palette)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, IslandPlayerLayout.artReach + 2)
                SynthVisualizer(barCount: 6, tint: tint, isPlaying: snapshot?.isPlaying ?? false,
                                seed: SynthVisualizer.seed(for: snapshot?.trackKey ?? ""), spacing: 2, framesPerSecond: 12)
                    .frame(width: 24, height: 16)
                    .frame(height: IslandPlayerLayout.artSize)
                    // On the right edge the remaining time and Open Music share.
                    .padding(.trailing, 10)
            }
            scrubber(snapshot, palette: palette, tint: tint)
                // Clear of the band's rounded bottom corners.
                .padding(.horizontal, 10)
            transport(snapshot, palette: palette)
                .padding(.horizontal, 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, -IslandPlayerLayout.artReach)
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(snapshot.map { IslandLayout.nowPlayingLabel(title: $0.title, artist: $0.artist) } ?? "")
        .task(id: snapshot?.trackKey) { await LyricsService.shared.load(snapshot) }
    }

    /// The line being sung, in the artist's place, while synced lyrics are on and loaded; the artist in the gaps.
    /// The player keeps its size: one line, cross-faded.
    private func lyricOrArtist(_ snapshot: NowPlayingSnapshot?, palette: ThemePalette) -> some View {
        let lines = LyricsService.shared.lines(for: snapshot)
        let paused = lines.isEmpty || !(snapshot?.isPlaying ?? false) || isAnimationPaused
        return TimelineView(.animation(minimumInterval: 0.25, paused: paused)) { context in
            let lyric = snapshot.flatMap { Self.lyric(in: lines, at: $0.elapsed(at: context.date)) }
            ZStack(alignment: .leading) {
                Text(verbatim: lyric ?? snapshot?.artist ?? "")
                    .panelFont(size: 12)
                    .foregroundColor(lyric == nil ? palette.bandInkSecondary : palette.bandInk)
                    .lineLimit(1).truncationMode(.tail)
                    .id(lyric ?? "")
                    .transition(.opacity)
            }
            .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: lyric)
        }
    }

    /// The words at `time`, or nil before the first line and in an instrumental gap.
    nonisolated static func lyric(in lines: [LyricLine], at time: TimeInterval?) -> String? {
        guard let time, let index = LRC.currentIndex(in: lines, at: time), !lines[index].text.isEmpty else { return nil }
        return lines[index].text
    }

    @ViewBuilder
    private func art(_ snapshot: NowPlayingSnapshot?, palette: ThemePalette) -> some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        if let image = ArtworkCache.shared.image(for: snapshot, points: IslandPlayerLayout.artSize) {
            Image(nsImage: image).resizable().interpolation(.high).scaledToFill().frame(width: IslandPlayerLayout.artSize, height: IslandPlayerLayout.artSize).clipShape(shape)
        } else {
            shape.fill(palette.bandInkSecondary.opacity(0.35)).frame(width: IslandPlayerLayout.artSize, height: IslandPlayerLayout.artSize)
        }
    }

    private func transport(_ snapshot: NowPlayingSnapshot?, palette: ThemePalette) -> some View {
        let playing = snapshot?.isPlaying ?? false
        return ZStack {
            HStack(spacing: 4) {
                control("backward.fill", String(localized: "Previous track"), palette) { service.send(.previous) }
                control(playing ? "pause.fill" : "play.fill", playing ? String(localized: "Pause") : String(localized: "Play"), palette) {
                    service.send(.togglePlayPause)
                }
                control("forward.fill", String(localized: "Next track"), palette) { service.send(.next) }
            }
            HStack {
                pageLink("Open Fleet", route: "fleet", palette)
                Spacer()
                pageLink("Open Music", route: "media", palette)
            }
        }
    }

    /// Leaves the player for the full panel on `route`.
    private func pageLink(_ title: LocalizedStringKey, route: String, _ palette: ThemePalette) -> some View {
        Button {
            NotchPanelManager.shared.expand(reason: .user)
            NotificationCenter.default.post(name: .notchDeckOpenPage, object: route)
        } label: {
            Text(title)
                .panelFont(size: 11)
                .foregroundColor(palette.bandInkSecondary)
                .frame(minHeight: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
    }

    private func control(_ symbol: String, _ label: String, _ palette: ThemePalette, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(palette.bandInk)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(label)
    }

    private func scrubber(_ snapshot: NowPlayingSnapshot?, palette: ThemePalette, tint: Color) -> some View {
        TimelineView(.animation(minimumInterval: 0.5, paused: !(snapshot?.isPlaying ?? false) || isAnimationPaused)) { context in
            let duration = snapshot?.duration
            let elapsed = dragFraction.flatMap { f in duration.map { $0 * f } } ?? snapshot?.elapsed(at: context.date)
            let fraction = dragFraction ?? IslandLayout.musicFraction(elapsed: elapsed, duration: duration)
            HStack(spacing: 8) {
                Text(verbatim: MusicTime.clock(elapsed))
                    .panelFont(size: 11, design: .monospaced) { $0.monospacedDigit() }
                    .foregroundColor(palette.bandInkSecondary)
                    .frame(width: 40, alignment: .leading)
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(palette.bandInkSecondary.opacity(0.2))
                        Capsule().fill(tint).frame(width: proxy.size.width * fraction)
                    }
                    .frame(height: 3)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard duration != nil else { return }
                            dragFraction = min(max(value.location.x / max(proxy.size.width, 1), 0), 1)
                        }
                        .onEnded { value in
                            let f = min(max(value.location.x / max(proxy.size.width, 1), 0), 1)
                            if let duration { service.send(.seek(to: duration * f)) }
                            dragFraction = nil
                        })
                }
                .frame(height: 24)
                Text(verbatim: MusicTime.remaining(elapsed: elapsed, duration: duration))
                    .panelFont(size: 11, design: .monospaced) { $0.monospacedDigit() }
                    .foregroundColor(palette.bandInkSecondary)
                    .frame(width: 46, alignment: .trailing)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "Playback position"))
            .accessibilityValue(MusicTime.accessibilityValue(elapsed: elapsed, duration: duration))
            .accessibilityAdjustableAction { direction in
                guard let duration, let elapsed else { return }
                let step: TimeInterval = direction == .increment ? 10 : -10
                service.send(.seek(to: min(max(elapsed + step, 0), duration)))
            }
        }
    }
}
