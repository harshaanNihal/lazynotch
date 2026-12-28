import AppKit
import SwiftUI

struct MusicView: View {
    private static let artSize: CGFloat = 96
    private static let seekStepSeconds: TimeInterval = 10
    private static let backdropHeight: CGFloat = 230
    /// How far the backdrop reaches past the page's side inset, so its soft edge sits at the panel edge.
    private static let backdropBleed: CGFloat = 48
    private static let pausedBackdropOpacity = 0.55

    var service: NowPlayingService = .shared
    var lyrics: LyricsService = .shared
    @Environment(\.cardPage) private var cardPage
    @Environment(\.panelScale) private var panelScale
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var dragProgress: Double?
    @State private var backdrop: CGImage?

    var body: some View {
        let snapshot = service.current
        let tone = Self.backdropTone()
        Group {
            if let snapshot {
                if cardPage == nil {
                    playerContent(snapshot)
                        .background(alignment: .top) { backdropView(isPlaying: snapshot.isPlaying) }
                } else {
                    playerCards(snapshot)
                }
            } else if cardPage == nil {
                emptyState
            } else {
                CardSplit(hasSide: false) { emptyState } side: { EmptyView() }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: cardPage == nil ? .infinity : nil, alignment: .leading)
        .task(id: (snapshot.map { "\($0.trackKey)|\($0.artworkData?.count ?? 0)" } ?? "") + tone.key) {
            guard cardPage == nil, let snapshot else { backdrop = nil; return }
            backdrop = await ArtworkCache.shared.backdrop(for: snapshot, tone: tone)
        }
        .task(id: snapshot?.trackKey) { await lyrics.load(snapshot) }
        .onAppear { service.retain() }
        .onDisappear { service.release() }
        .onChange(of: service.current?.trackKey) { _, _ in
            dragProgress = nil
        }
    }

    private func playerContent(_ snapshot: NowPlayingSnapshot) -> some View {
        let tint = IslandTint.color(for: snapshot, fallback: TerminalColors.secondaryText)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 16 * panelScale) {
                artworkView(snapshot)
                titleColumn(snapshot)
            }

            scrubberAndTimes(snapshot, tint: tint)
                .padding(.top, 18 * panelScale)

            transportControls(isPlaying: snapshot.isPlaying)
                .padding(.top, 8 * panelScale)

            lyricsBlock(snapshot)
                .padding(.top, 14 * panelScale)

            Spacer(minLength: 12 * panelScale)

            sourcesLine(snapshot)
        }
        .padding(.top, 8 * panelScale)
        .padding(.bottom, 4 * panelScale)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// With "Show lyrics" on and synced lines found: the line being sung, and the next one dimmed. A note stands in
    /// for an instrumental gap. A fixed height, so a long line never moves the sources line.
    @ViewBuilder
    private func lyricsBlock(_ snapshot: NowPlayingSnapshot) -> some View {
        let lines = lyrics.lines(for: snapshot)
        if !lines.isEmpty {
            lyricTimeline(snapshot, lines: lines) { index in
                let current = index.map { lines[$0].text } ?? ""
                let next = lines[(index.map { $0 + 1 } ?? 0)...].first { !$0.text.isEmpty }?.text ?? ""
                ZStack(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 4 * panelScale) {
                        Text(verbatim: current.isEmpty ? "♪" : current)
                            .panelFont(size: 15, weight: .medium)
                            .foregroundColor(current.isEmpty ? TerminalColors.dimmedText : NightPalette.ink)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(verbatim: next)
                            .panelFont(size: 12)
                            .foregroundColor(TerminalColors.dimmedText)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .id(index ?? -1)
                    .transition(.opacity)
                }
                .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: index)
                .frame(maxWidth: .infinity, minHeight: 62 * panelScale, maxHeight: 62 * panelScale, alignment: .topLeading)
            }
        }
    }

    /// Redraws its content as the song moves; VoiceOver hears the line being sung.
    private func lyricTimeline(_ snapshot: NowPlayingSnapshot, lines: [LyricLine], @ViewBuilder content: @escaping (Int?) -> some View) -> some View {
        TimelineView(.animation(minimumInterval: 0.25, paused: !snapshot.isPlaying || isAnimationPaused)) { context in
            let index = snapshot.elapsed(at: context.date).flatMap { LRC.currentIndex(in: lines, at: $0) }
            content(index)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Lyrics"))
                .accessibilityValue(index.map { lines[$0].text } ?? "")
        }
    }

    // MARK: - Cards

    private static let cardArtSize: CGFloat = 112

    /// The track on the main card; beside it the lyrics, else where else to listen from, else nothing.
    private func playerCards(_ snapshot: NowPlayingSnapshot) -> some View {
        let lines = lyrics.lines(for: snapshot)
        let target = Self.switchTarget(sources: service.sources, current: service.currentSource, preferred: service.preferred, playerName: Self.runningPlayerName())
        let app = Self.sourceName(for: snapshot)
        let theme = ThemeStore.shared.resolved
        let tint = Self.scrubberTint(
            IslandTint.color(for: snapshot, fallback: TerminalColors.secondaryText),
            on: theme.material.grounds(theme.palette, isLight: theme.colorScheme == .light), fallback: TerminalColors.secondaryText
        )
        // The side card names the app when it has nothing else to head it with.
        let artistLine = [snapshot.artist, lines.isEmpty && target != nil ? "" : app ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
        return CardSplit(hasSide: !lines.isEmpty || target != nil) {
            VStack(alignment: .leading, spacing: 14 * panelScale) {
                HStack(spacing: 16 * panelScale) {
                    artworkView(snapshot, side: Self.cardArtSize)
                    VStack(alignment: .leading, spacing: 3 * panelScale) {
                        Text(snapshot.title)
                            .cardHeadline()
                            .lineLimit(2)
                        if !artistLine.isEmpty {
                            Text(verbatim: artistLine)
                                .panelFont(size: 13)
                                .foregroundColor(TerminalColors.secondaryText)
                                .lineLimit(1)
                        }
                        cardTransport(isPlaying: snapshot.isPlaying)
                            .padding(.top, 6 * panelScale)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                scrubberAndTimes(snapshot, tint: tint)
            }
        } side: {
            VStack(alignment: .leading, spacing: 10 * panelScale) {
                if !lines.isEmpty { lyricsCard(snapshot, lines: lines) }
                if let target {
                    if lines.isEmpty, let app {
                        Text("Playing in \(app)")
                            .panelFont(size: 13, weight: .semibold)
                            .foregroundColor(TerminalColors.primaryText)
                    }
                    switchAction(target)
                }
            }
            // Centres the lyrics in the height the main card sets.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    /// The line before, the one being sung and the two after. Every line keeps its room, so the panel never changes
    /// height as the song moves.
    private func lyricsCard(_ snapshot: NowPlayingSnapshot, lines: [LyricLine]) -> some View {
        lyricTimeline(snapshot, lines: lines) { index in
            let text = { (offset: Int) -> String in
                let at = (index ?? -1) + offset
                return lines.indices.contains(at) ? lines[at].text : ""
            }
            let line = { (offset: Int) in
                Text(verbatim: text(offset).isEmpty ? " " : text(offset))
                    .panelFont(size: 12)
                    .foregroundColor(offset == 2 ? TerminalColors.dimmedText : TerminalColors.secondaryText)
                    .lineLimit(1)
            }
            VStack(alignment: .leading, spacing: 8 * panelScale) {
                line(-1)
                Text(verbatim: text(0).isEmpty ? " " : text(0))
                    .panelFont(size: 15, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(2, reservesSpace: true)
                    // An instrumental gap.
                    .overlay(alignment: .topLeading) {
                        if text(0).isEmpty {
                            Image(systemName: "music.note")
                                .panelIcon(size: 13, weight: .medium)
                                .foregroundColor(TerminalColors.dimmedText)
                        }
                    }
                line(1)
                line(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: index)
        }
    }

    private func cardTransport(isPlaying: Bool) -> some View {
        HStack(spacing: 6 * panelScale) {
            transportButton("backward.fill", label: String(localized: "Previous track")) { service.send(.previous) }
            transportButton(isPlaying ? "pause.fill" : "play.fill", label: isPlaying ? String(localized: "Pause") : String(localized: "Play"), isMain: true) {
                service.send(.togglePlayPause)
            }
            .keyboardShortcut(.space, modifiers: [])
            transportButton("forward.fill", label: String(localized: "Next track")) { service.send(.next) }
        }
        // The first symbol, not its hit area, lines up with the title.
        .padding(.leading, -9 * panelScale)
    }

    private func transportButton(_ icon: String, label: String, isMain: Bool = false, action: @escaping () -> Void) -> some View {
        let palette = ThemeStore.shared.resolved.palette
        let side = (isMain ? 36 : 30) * panelScale
        return Button(action: action) {
            Image(systemName: icon)
                .panelIcon(size: 14, weight: .semibold)
                .foregroundColor(isMain ? palette.well : palette.inkPrimary)
                .frame(width: side, height: side)
                .background { if isMain { Circle().fill(palette.inkPrimary) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .help(label)
        .accessibilityLabel(label)
    }

    /// The artwork's colour where it shows on the card, else a plain ink.
    static func scrubberTint(_ tint: Color, on grounds: [Color], fallback: Color) -> Color {
        grounds.allSatisfy { ThemePalette.contrastRatio(tint, $0) >= 3 } ? tint : fallback
    }

    /// A blurred, toned copy of the cover behind the top of the page, made once per track. Paused, it dims.
    @ViewBuilder
    private func backdropView(isPlaying: Bool) -> some View {
        if let backdrop {
            Image(decorative: backdrop, scale: 1)
                .resizable()
                .interpolation(.high)
                .frame(height: Self.backdropHeight * panelScale)
                .padding(.horizontal, -Self.backdropBleed * panelScale)
                .opacity(isPlaying ? 1 : Self.pausedBackdropOpacity)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: isPlaying)
                .accessibilityHidden(true)
                .allowsHitTesting(false)
        }
    }

    private func artworkView(_ snapshot: NowPlayingSnapshot, side: CGFloat = MusicView.artSize) -> some View {
        let size = side * panelScale
        let radius = themedRadius(10 * panelScale)
        return ZStack {
            if let image = ArtworkCache.shared.image(for: snapshot, points: size) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
            } else {
                NightPalette.well
                // The same slate hairline the other tiles use, so the edge holds on the night field.
                RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(NightPalette.slate, lineWidth: 1)
                Image(systemName: "music.note")
                    .panelIcon(size: 28, weight: .light)
                    .foregroundColor(NightPalette.slate)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
        .accessibilityHidden(true)
    }

    private func titleColumn(_ snapshot: NowPlayingSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(verbatim: Self.kicker(for: snapshot))
                .panelKicker()
                .lineLimit(1)

            Text(snapshot.title)
                .panelFont(size: 26, weight: .semibold, design: ThemeStore.shared.resolved.typography.headlineFollowsPack ? nil : .serif)
                .foregroundColor(NightPalette.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .truncationMode(.tail)
                .accessibilityAddTraits(.isHeader)
                .padding(.top, 3 * panelScale)

            if !snapshot.artist.isEmpty {
                Text(snapshot.artist)
                    .panelFont(size: 13, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .padding(.top, 3 * panelScale)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func scrubberAndTimes(_ snapshot: NowPlayingSnapshot, tint: Color) -> some View {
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
                scrubberBar(fraction: fraction, displayElapsed: displayElapsed, duration: duration, tint: tint)

                HStack {
                    Text(verbatim: MusicTime.clock(duration != nil || snapshot.elapsed != nil ? displayElapsed : nil))
                        .panelFont(size: 11, weight: .regular, design: .monospaced, transform: { $0.monospacedDigit() })
                        .foregroundColor(TerminalColors.secondaryText)
                    Spacer(minLength: 0)
                    if let duration {
                        Text(verbatim: MusicTime.remaining(elapsed: displayElapsed, duration: duration))
                            .panelFont(size: 11, weight: .regular, design: .monospaced, transform: { $0.monospacedDigit() })
                            .foregroundColor(TerminalColors.secondaryText)
                    }
                }
            }
        }
    }

    private func scrubberBar(fraction: Double, displayElapsed: TimeInterval, duration: TimeInterval?, tint: Color) -> some View {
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
                    .fill(tint)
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
        .accessibilityValue(MusicTime.accessibilityValue(elapsed: displayElapsed, duration: duration))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: seek(by: Self.seekStepSeconds, from: displayElapsed, duration: duration)
            case .decrement: seek(by: -Self.seekStepSeconds, from: displayElapsed, duration: duration)
            @unknown default: break
            }
        }
        .focusable(canSeek)
        .onKeyPress(.rightArrow) {
            guard canSeek else { return .ignored }
            seek(by: Self.seekStepSeconds, from: displayElapsed, duration: duration)
            return .handled
        }
        .onKeyPress(.leftArrow) {
            guard canSeek else { return .ignored }
            seek(by: -Self.seekStepSeconds, from: displayElapsed, duration: duration)
            return .handled
        }
    }

    private func seek(by delta: TimeInterval, from elapsed: TimeInterval, duration: TimeInterval?) {
        guard let duration else { return }
        service.send(.seek(to: Self.seekTarget(elapsed: elapsed, delta: delta, duration: duration)))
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
            .keyboardShortcut(.space, modifiers: [])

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

    /// "Playing in Chrome" with a text action to move to the other source. Shown only when there is another source to move to.
    @ViewBuilder
    private func sourcesLine(_ snapshot: NowPlayingSnapshot) -> some View {
        if let target = Self.switchTarget(sources: service.sources, current: service.currentSource, preferred: service.preferred, playerName: Self.runningPlayerName()) {
            HStack(spacing: 10 * panelScale) {
                if let app = Self.sourceName(for: snapshot) {
                    Text("Playing in \(app)")
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.dimmedText)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                switchAction(target)

                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .contain)
        }
    }

    private func switchAction(_ target: SwitchTarget) -> some View {
        PanelTextAction(
            title: target.title,
            role: .quiet,
            size: .regular,
            accessibilityLabel: target.accessibilityLabel,
            action: { service.prefer(target.source) }
        )
        .frame(minHeight: 24 * panelScale)
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                Image(systemName: "music.note")
                    .panelIcon(size: 24, weight: .regular)
                    .foregroundColor(NightPalette.slate)
                    .accessibilityHidden(true)

                if service.needsAutomationPermission {
                    PanelHeadline(String(localized: "Music needs permission"))
                        .padding(.top, 10 * panelScale)

                    Text("Allow lazyNotch to control Music and Spotify under Privacy & Security › Automation, then play something.")
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.secondaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6 * panelScale)

                    PanelTextAction(title: "Open System Settings") {
                        guard let url = Self.automationSettingsURL else { return }
                        NSWorkspace.shared.open(url)
                    }
                    .padding(.top, 8 * panelScale)
                } else {
                    PanelHeadline(String(localized: "Nothing playing"))
                        .padding(.top, 10 * panelScale)

                    Text("Start audio in Music, Spotify, or a browser to control it here.")
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.secondaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 6 * panelScale)
                }
            }
            .padding(.horizontal, 12 * panelScale)
            .padding(.vertical, cardPage == nil ? 0 : 18 * panelScale)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: cardPage == nil ? .infinity : nil)
    }

    // MARK: - Pure helpers

    /// Privacy & Security › Automation, the same deep link Day uses for Calendars and Reminders.
    static let automationSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")

    nonisolated static func seekTarget(elapsed: TimeInterval, delta: TimeInterval, duration: TimeInterval) -> TimeInterval {
        min(duration, max(0, elapsed + delta))
    }

    struct SwitchTarget: Equatable {
        let source: NowPlayingSource?
        let title: LocalizedStringKey
        let accessibilityLabel: String
    }

    /// Where the "Switch to" action goes, or nil when there is nowhere to switch.
    /// The system source is tried first, so the other source is Music or Spotify, and only when one of them is running.
    static func switchTarget(sources: [NowPlayingSource], current: NowPlayingSource?, preferred: NowPlayingSource?, playerName: String?) -> SwitchTarget? {
        if preferred != nil, sources.contains(.mediaRemote) {
            return SwitchTarget(source: nil, title: "Switch to system audio", accessibilityLabel: String(localized: "Switch to system audio"))
        }
        if current == .mediaRemote, sources.contains(.appleScript), let playerName {
            return SwitchTarget(source: .appleScript, title: "Switch to \(playerName)", accessibilityLabel: String(localized: "Switch to \(playerName)"))
        }
        return nil
    }

    private static func runningPlayerName() -> String? {
        if CaptureMode.isOn { return nil }  // which apps are open is the owner's, not sample data
        return NowPlayingAppleScript.bundleIDs
            .first { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty }
            .map(NowPlayingAppleScript.appName(for:))
    }

    /// The backdrop's luminance bound from this theme's inks, so text keeps 4.5:1 over it.
    private static func backdropTone() -> MusicBackdrop.Tone {
        let palette = ThemeStore.shared.resolved.palette
        let inks = [palette.inkPrimary, palette.inkSecondary, palette.inkDimText].map { ArtworkTint.relativeLuminance(ArtworkTint.rgb(of: $0)) }
        return .make(isLight: ChartPalette.isLight(palette), inkLuminances: inks)
    }

    /// "Now Playing · Chrome" or "Paused · Chrome".
    private static func kicker(for snapshot: NowPlayingSnapshot) -> String {
        let state = snapshot.isPlaying ? String(localized: "Now Playing") : String(localized: "Paused")
        guard let name = sourceName(for: snapshot) else { return state }
        return "\(state) · \(name)"
    }

    private static func sourceName(for snapshot: NowPlayingSnapshot) -> String? {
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
        return nil
    }
}

extension View {
    /// A card's one headline: 18 pt semibold, in the theme's headline face.
    func cardHeadline() -> some View {
        panelFont(size: 18, weight: .semibold, design: ThemeStore.shared.resolved.typography.headlineFollowsPack ? nil : .serif)
            .foregroundColor(TerminalColors.primaryText)
            .accessibilityAddTraits(.isHeader)
    }
}
