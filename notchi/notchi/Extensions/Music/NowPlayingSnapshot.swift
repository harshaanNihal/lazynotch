import Foundation

nonisolated struct NowPlayingSnapshot: Equatable, Sendable {
    var title: String
    var artist: String
    var album: String
    var artworkData: Data?
    var duration: TimeInterval?
    /// Playback position at `timestamp`. Use `elapsed(at:)` for the live value.
    var elapsed: TimeInterval?
    /// When `elapsed` was sampled.
    var timestamp: Date
    var playbackRate: Double
    var isPlaying: Bool
    var bundleIdentifier: String?
    var appName: String?

    /// Position at `date`, extrapolated from the sample while playing and clamped to the track.
    func elapsed(at date: Date) -> TimeInterval? {
        guard let elapsed else { return nil }
        var value = elapsed
        if isPlaying { value += max(0, date.timeIntervalSince(timestamp)) * playbackRate }
        if let duration { value = min(value, duration) }
        return max(0, value)
    }

    /// Same track, ignoring position and artwork.
    var trackKey: String { "\(bundleIdentifier ?? "")|\(title)|\(artist)|\(album)" }
}

nonisolated enum NowPlayingCommand: Equatable, Sendable {
    case togglePlayPause, play, pause, next, previous
    case seek(to: TimeInterval)
}

nonisolated enum NowPlayingSource: String, Sendable {
    case mediaRemote, appleScript, sample
}

/// A source of Now Playing data. Callbacks and calls happen on the main actor.
@MainActor
protocol NowPlayingBackend: AnyObject {
    /// False when the backend cannot work on this Mac (missing helper, adapter refused).
    var isAvailable: Bool { get }
    /// Begins reporting; `nil` means nothing is playing. Calling twice without `stop()` is a no-op.
    func start(onUpdate: @escaping @MainActor (NowPlayingSnapshot?) -> Void)
    func stop()
    func send(_ command: NowPlayingCommand)
    /// True while the backend found a player it is not allowed to read (macOS Automation denied).
    var needsPermission: Bool { get }
}

extension NowPlayingBackend {
    var needsPermission: Bool { false }
}
