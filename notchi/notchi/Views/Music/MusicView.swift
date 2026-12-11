import AppKit
import SwiftUI

struct MusicView: View {
    static let visualizerBarCount = 24
    private static let artSize: CGFloat = 140
    private static let seekStepSeconds: TimeInterval = 10

    private let service = NowPlayingService.shared
    @Environment(\.panelScale) private var panelScale
    @Environment(\.isAnimationPaused) private var isAnimationPaused

    @State private var dragProgress: Double?
    @State private var cachedArtworkData: Data?
    @State private var cachedArtworkImage: NSImage?
    @State private var cachedTint: Color = NightPalette.glowInk

    var body: some View {
        Group {
            if let snapshot = service.current {
                playerContent(snapshot)
            } else {
                emptyState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            service.retain()
            syncArtworkCache(from: service.current?.artworkData)
        }
        .onDisappear {
            service.release()
        }
        .onChange(of: service.current?.artworkData) { _, data in
            syncArtworkCache(from: data)
        }
        .onChange(of: service.current?.trackKey) { _, _ in
            dragProgress = nil
        }
    }

    private func playerContent(_ snapshot: NowPlayingSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 16 * panelScale) {
                artworkView
                metadataColumn(snapshot)
            }

            SynthVisualizer(
                barCount: Self.visualizerBarCount,
                tint: cachedTint,
                isPlaying: snapshot.isPlaying,
                seed: Self.visualizerSeed(for: snapshot.title),
                spacing: 4 * panelScale
            )
            .frame(height: 34 * panelScale)
            .padding(.top, 20 * panelScale)

            if service.sources.count > 1 {
                sourcesRow
                    .padding(.top, 14 * panelScale)
            }
        }
        .padding(.horizontal, 6 * panelScale)
        .padding(.top, 4 * panelScale)
    }

    private var artworkView: some View {
        let size = Self.artSize * panelScale
        let radius = themedRadius(14 * panelScale)
        return ZStack {
            if let image = cachedArtworkImage {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                NightPalette.well
                Image(systemName: "music.note")
                    .panelIcon(size: 36, weight: .light)
                    .foregroundColor(NightPalette.slate)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .shadow(color: .black.opacity(0.45), radius: 8, y: 3)
        .accessibilityHidden(true)
    }

    private func metadataColumn(_ snapshot: NowPlayingSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Self.sourceTitle(for: snapshot))
                .panelKicker()
                .lineLimit(1)

            PanelHeadline(snapshot.title)
                .lineLimit(2)
                .truncationMode(.tail)
                .padding(.top, 3 * panelScale)

            if !snapshot.artist.isEmpty {
                Text(snapshot.artist)
                    .panelFont(size: 13, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.top, 2 * panelScale)
            }

            scrubberAndTimes(snapshot)
                .padding(.top, 6 * panelScale)

            transportControls(isPlaying: snapshot.isPlaying)
                .padding(.top, 12 * panelScale)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func scrubberAndTimes(_ snapshot: NowPlayingSnapshot) -> some View {
        let duration = snapshot.duration.flatMap { $0 > 0 ? $0 : nil }
        return TimelineView(.animation(minimumInterval: 0.5, paused: !snapshot.isPlaying || isAnimationPaused)) { context in
            let liveElapsed = snapshot.elapsed(at: context.date) ?? 0
            let displayElapsed = (dragProgress.flatMap { progress in
                duration.map { progress * $0 }
            }) ?? liveElapsed
            let fraction: Double = if let dragProgress {
                dragProgress
            } else if let duration {
                min(1, max(0, liveElapsed / duration))
            } else {
                0
            }

            VStack(alignment: .leading, spacing: 0) {
                scrubberBar(fraction: fraction, displayElapsed: displayElapsed, duration: duration)

                HStack {
                    Text(Self.elapsedLabel(elapsed: displayElapsed, hasPosition: duration != nil || snapshot.elapsed != nil))
                        .panelFont(size: 11, weight: .regular, design: .monospaced, transform: { $0.monospacedDigit() })
                        .foregroundColor(TerminalColors.secondaryText)
                    Spacer(minLength: 0)
                    if let duration {
                        Text(Self.formatRemaining(elapsed: displayElapsed, duration: duration))
                            .panelFont(size: 11, weight: .regular, design: .monospaced, transform: { $0.monospacedDigit() })
                            .foregroundColor(TerminalColors.secondaryText)
                    }
                }
            }
        }
    }

    private func scrubberBar(fraction: Double, displayElapsed: TimeInterval, duration: TimeInterval?) -> some View {
        let trackHeight = 3 * panelScale
        let thumbSize = 8 * panelScale
        let canSeek = duration != nil

        return GeometryReader { geometry in
            let width = max(1, geometry.size.width)
            let clamped = min(1, max(0, fraction))
            let fillWidth = width * clamped
            let thumbX = min(max(0, fillWidth - thumbSize / 2), max(0, width - thumbSize))

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(NightPalette.slateDeep)
                    .frame(height: trackHeight)

                Capsule()
                    .fill(cachedTint)
                    .frame(width: fillWidth, height: trackHeight)

                if canSeek {
                    Circle()
                        .fill(NightPalette.ink)
                        .frame(width: thumbSize, height: thumbSize)
                        .offset(x: thumbX)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard canSeek else { return }
                        dragProgress = min(1, max(0, value.location.x / width))
                    }
                    .onEnded { value in
                        guard let duration else { dragProgress = nil; return }
                        let finalFraction = min(1, max(0, value.location.x / width))
                        dragProgress = nil
                        service.send(.seek(to: finalFraction * duration))
                    }
            )
        }
        .frame(height: 24 * panelScale)
        .allowsHitTesting(canSeek)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Playback position"))
        .accessibilityValue(Self.scrubberAccessibilityValue(elapsed: displayElapsed, duration: duration))
        .accessibilityAdjustableAction { direction in
            guard let duration else { return }
            let target: TimeInterval = switch direction {
            case .increment: min(duration, displayElapsed + Self.seekStepSeconds)
            case .decrement: max(0, displayElapsed - Self.seekStepSeconds)
            @unknown default: displayElapsed
            }
            service.send(.seek(to: target))
        }
    }

    private func transportControls(isPlaying: Bool) -> some View {
        HStack(spacing: 14 * panelScale) {
            PanelTextAction(
                title: "Prev",
                icon: "backward.fill",
                role: .quiet,
                accessibilityLabel: String(localized: "Previous track"),
                action: { service.send(.previous) }
            )
            .frame(minHeight: 24 * panelScale)

            PanelTextAction(
                title: isPlaying ? "Pause" : "Play",
                icon: isPlaying ? "pause.fill" : "play.fill",
                role: .normal,
                accessibilityLabel: isPlaying ? String(localized: "Pause") : String(localized: "Play"),
                action: { service.send(.togglePlayPause) }
            )
            .frame(minHeight: 24 * panelScale)

            PanelTextAction(
                title: "Next",
                icon: "forward.fill",
                role: .quiet,
                accessibilityLabel: String(localized: "Next track"),
                action: { service.send(.next) }
            )
            .frame(minHeight: 24 * panelScale)
        }
    }

    private var sourcesRow: some View {
        HStack(spacing: 10 * panelScale) {
            Text("Sources")
                .panelKicker()

            ForEach(service.sources, id: \.self) { source in
                let isActive = source == service.currentSource
                HStack(spacing: 4 * panelScale) {
                    if isActive {
                        Circle()
                            .fill(NightPalette.glowInk)
                            .frame(width: 5 * panelScale, height: 5 * panelScale)
                            .accessibilityHidden(true)
                    }
                    Text(Self.sourceLabel(source))
                        .panelFont(size: 11, weight: isActive ? .semibold : .regular)
                        .foregroundColor(isActive ? TerminalColors.primaryText : TerminalColors.dimmedText)
                }
            }

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                Image(systemName: "music.note")
                    .panelIcon(size: 24, weight: .regular)
                    .foregroundColor(NightPalette.slate)
                    .accessibilityHidden(true)

                PanelHeadline(String(localized: "Nothing playing"))
                    .padding(.top, 10 * panelScale)

                Text("Start audio in Music, Spotify, or a browser to control it here.")
                    .panelFont(size: 12)
                    .foregroundColor(TerminalColors.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6 * panelScale)
            }
            .padding(.horizontal, 12 * panelScale)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func syncArtworkCache(from data: Data?) {
        guard data != cachedArtworkData || (data == nil && cachedArtworkImage != nil) else { return }
        cachedArtworkData = data
        cachedArtworkImage = data.flatMap(NSImage.init(data:))
        cachedTint = ArtworkTint.tint(from: data, fallback: NightPalette.glowInk)
    }

    // MARK: - Pure helpers

    nonisolated static func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite else { return "00:00" }
        let total = max(0, Int(seconds.rounded(.down)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    nonisolated static func formatRemaining(elapsed: TimeInterval, duration: TimeInterval) -> String {
        guard elapsed.isFinite, duration.isFinite else { return "-00:00" }
        let total = max(0, Int(duration.rounded(.down)))
        let pos = min(total, max(0, Int(elapsed.rounded(.down))))
        return "-\(formatTime(TimeInterval(max(0, total - pos))))"
    }

    nonisolated static func elapsedLabel(elapsed: TimeInterval, hasPosition: Bool) -> String {
        hasPosition ? formatTime(elapsed) : "--:--"
    }

    nonisolated static func visualizerSeed(for title: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in title.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return hash
    }

    private static func sourceTitle(for snapshot: NowPlayingSnapshot) -> String {
        if let appName = snapshot.appName, !appName.isEmpty {
            return appName
        }
        if let bundleID = snapshot.bundleIdentifier, !bundleID.isEmpty {
            if bundleID == NowPlayingAppleScript.spotifyID { return "Spotify" }
            if bundleID == NowPlayingAppleScript.musicID { return "Music" }
            if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first?.localizedName,
               !running.isEmpty {
                return running
            }
        }
        return String(localized: "Now Playing")
    }

    private static func sourceLabel(_ source: NowPlayingSource) -> String {
        switch source {
        case .mediaRemote: String(localized: "System")
        case .appleScript: String(localized: "Music / Spotify")
        case .sample: String(localized: "Sample")
        }
    }

    private static func scrubberAccessibilityValue(elapsed: TimeInterval, duration: TimeInterval?) -> String {
        let elapsedText = formatTime(elapsed)
        guard let duration else { return elapsedText }
        return String(localized: "\(elapsedText) of \(formatTime(duration))")
    }
}
