#if DEBUG
import AppKit

/// Fake player for UI work: `NOTCHDECK_MEDIA_SAMPLE=1`. Playing "Night Drive"; toggling pauses it.
/// Position is extrapolated from the snapshot, so it advances without any timer.
@MainActor
final class SampleNowPlayingBackend: NowPlayingBackend {
    private var onUpdate: (@MainActor (NowPlayingSnapshot?) -> Void)?
    private var snapshot = NowPlayingSnapshot(
        title: "Night Drive", artist: "Sample Artist", album: "Sample Album",
        artworkData: SampleNowPlayingBackend.artwork(), duration: 222, elapsed: 64,
        timestamp: Date(), playbackRate: 1, isPlaying: true,
        bundleIdentifier: "com.apple.Music", appName: "Music")

    var isAvailable: Bool { true }

    func start(onUpdate: @escaping @MainActor (NowPlayingSnapshot?) -> Void) {
        guard self.onUpdate == nil else { return }
        self.onUpdate = onUpdate
        onUpdate(snapshot)
    }

    func stop() { onUpdate = nil }

    func send(_ command: NowPlayingCommand) {
        let now = Date()
        let position = snapshot.elapsed(at: now) ?? 0
        switch command {
        case .togglePlayPause: snapshot.isPlaying.toggle()
        case .play: snapshot.isPlaying = true
        case .pause: snapshot.isPlaying = false
        case .next, .previous: snapshot.elapsed = 0; snapshot.timestamp = now; onUpdate?(snapshot); return
        case .seek(let t): snapshot.elapsed = t; snapshot.timestamp = now; onUpdate?(snapshot); return
        }
        snapshot.elapsed = position
        snapshot.timestamp = now
        snapshot.playbackRate = snapshot.isPlaying ? 1 : 0
        onUpdate?(snapshot)
    }

    private static func artwork() -> Data? {
        let size = NSSize(width: 300, height: 300)
        let image = NSImage(size: size)
        image.lockFocus()
        NSGradient(colors: [.systemIndigo, .systemPurple, .systemPink])?.draw(in: NSRect(origin: .zero, size: size), angle: 315)
        image.unlockFocus()
        guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }
}
#endif
