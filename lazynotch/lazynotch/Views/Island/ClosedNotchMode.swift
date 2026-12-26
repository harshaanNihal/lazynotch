import SwiftUI

/// What the closed notch's ears show. Needs-you always wins, then a running or paused Focus session,
/// then playing music, then the configured slots (and Live Ears readouts) as before.
nonisolated enum ClosedNotchMode: Equatable {
    case needsYou, focus, music, slots

    struct Settings: Equatable {
        var showNowPlaying = true
        var showFocus = true

        /// While quiet there is no song and no countdown.
        @MainActor
        static func current(in defaults: UserDefaults = .standard, isQuiet: Bool? = nil) -> Settings {
            let isQuiet = isQuiet ?? CallQuiet.shared.isQuiet
            return Settings(
                showNowPlaying: !isQuiet && AppSettings.showNowPlayingInNotch(in: defaults),
                showFocus: !isQuiet && AppSettings.showFocusInNotch(in: defaults)
            )
        }
    }

    /// - Parameter readoutShowing: a done or failed readout is on screen. The island steps aside for its dwell so the
    ///   full ears can show the agent's name and status (D2); unlike `.needsYou` this does not fold an open player.
    static func resolve(needsYou: Bool, readoutShowing: Bool = false, focusPhase: FocusPhase, nowPlaying: NowPlayingSnapshot?, settings: Settings) -> ClosedNotchMode {
        if needsYou { return .needsYou }
        if readoutShowing { return .slots }
        if settings.showFocus, focusPhase != .idle { return .focus }
        if settings.showNowPlaying, nowPlaying?.isPlaying == true { return .music }
        return .slots
    }

    /// True for the two island views, which replace the slots.
    var isIsland: Bool { self == .focus || self == .music }
}

/// Pure maths for the island: progress fractions, ear growth and the VoiceOver text.
nonisolated enum IslandLayout {
    /// Room each ear needs for its art or creature with the same insets the readout lines use.
    static let iconGrowth: CGFloat = 16 + EarLayout.outerInset + EarLayout.innerInset

    /// Share of the track played, 0...1; 0 while the duration or position is unknown.
    static func musicFraction(elapsed: TimeInterval?, duration: TimeInterval?) -> Double {
        guard let elapsed, let duration, duration > 0 else { return 0 }
        return min(max(elapsed / duration, 0), 1)
    }

    /// Share of the Focus run still to go, 1 at the start and 0 at the end.
    static func focusRemainingFraction(remaining: TimeInterval, duration: TimeInterval) -> Double {
        guard duration > 0 else { return 0 }
        return min(max(remaining / duration, 0), 1)
    }

    /// Per-side growth of the closed notch: at least what the icon needs, at most `EarLayout.maxGrowth`.
    static func growth(for mode: ClosedNotchMode, timeWidth: CGFloat) -> CGFloat {
        switch mode {
        case .music: min(EarLayout.maxGrowth, iconGrowth)
        case .focus: min(EarLayout.maxGrowth, max(iconGrowth, ceil(timeWidth) + EarLayout.outerInset + EarLayout.innerInset))
        case .needsYou, .slots: 0
        }
    }

    /// Rounds up, as the Focus page's clock does, so the notch and the page show the same second.
    static func time(_ remaining: TimeInterval) -> String {
        let seconds = Int(max(0, remaining).rounded(.up))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// The widest the countdown gets, as "88:88" in the ear's face.
    @MainActor
    static var focusTimeWidth: CGFloat {
        let font = NSFontManager.shared.convert(ThemeStore.shared.resolved.typography.nsFont(size: EarLayout.textSize), toHaveTrait: .boldFontMask)
        return ("88:88" as NSString).size(withAttributes: [.font: font]).width
    }

    static func minutesLeft(_ remaining: TimeInterval) -> String {
        let minutes = max(1, Int((remaining / 60).rounded(.up)))
        return Duration.seconds(minutes * 60).formatted(.units(allowed: [.minutes], width: .wide))
    }

    static func nowPlayingLabel(title: String, artist: String) -> String {
        artist.isEmpty ? String(localized: "Now playing: \(title)") : String(localized: "Now playing: \(title) by \(artist)")
    }
}
