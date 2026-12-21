import AppKit
import Observation

/// Now Playing for the whole Mac. Backends run only while at least one consumer has called `retain()`.
/// Order is priority: the first backend that reports a track wins, later ones start only when the
/// earlier ones are unavailable or silent.
@MainActor @Observable
final class NowPlayingService {
    static let shared = NowPlayingService()

    private(set) var current: NowPlayingSnapshot?
    /// Backends that can work on this Mac, in priority order.
    private(set) var sources: [NowPlayingSource] = []
    /// Backend `current` came from.
    private(set) var currentSource: NowPlayingSource?
    /// Nothing is playing because a player refused Automation (-1743), not because it is stopped.
    /// Music shows the permission action instead of "Nothing playing".
    private(set) var needsAutomationPermission = false
    /// The source the user asked for with `prefer(_:)`. It is tried first; if it has nothing playing, the usual order applies.
    private(set) var preferred: NowPlayingSource?

    @ObservationIgnored private let defaults: UserDefaults
    nonisolated static let preferredKey = "nowPlayingPreferredSource"
    @ObservationIgnored private var entries: [(source: NowPlayingSource, backend: NowPlayingBackend)]
    @ObservationIgnored private var consumers = 0
    @ObservationIgnored private var started: Set<Int> = []
    @ObservationIgnored private var reported: Set<Int> = []
    @ObservationIgnored private var latest: [Int: NowPlayingSnapshot] = [:]

    init(backends: [(NowPlayingSource, NowPlayingBackend)]? = nil, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // The "Switch to" choice survives a relaunch. If that player isn't playing, reconcile falls back to the usual order.
        preferred = defaults.string(forKey: Self.preferredKey).flatMap(NowPlayingSource.init(rawValue:))
        if let backends {
            entries = backends
        } else {
            #if DEBUG
            if ProcessInfo.processInfo.environment["NOTCHDECK_MEDIA_SAMPLE"] == "1" {
                entries = [(.sample, SampleNowPlayingBackend())]
                refreshSources()
                return
            }
            #endif
            // Capture mode (DEBUG): nothing is playing unless the sample backend above was asked for.
            if CaptureMode.isOn { entries = []; refreshSources(); return }
            entries = [(.mediaRemote, MediaRemoteBackend()), (.appleScript, AppleScriptBackend())]
        }
        refreshSources()
    }

    func retain() {
        consumers += 1
        if consumers == 1 { reconcile() }
    }

    func release() {
        guard consumers > 0 else { return }
        consumers -= 1
        guard consumers == 0 else { return }
        for i in started { entries[i].backend.stop() }
        started = []; reported = []; latest = [:]
        current = nil; currentSource = nil
        needsAutomationPermission = false
    }

    /// Tries `source` first (nil restores the normal priority order).
    func prefer(_ source: NowPlayingSource?) {
        guard source != preferred else { return }
        preferred = source
        defaults.set(source?.rawValue, forKey: Self.preferredKey)
        reconcile()
    }

    /// Sends to the backend that supplies `current`, else the first available one.
    func send(_ command: NowPlayingCommand) {
        let index = entries.firstIndex { $0.source == currentSource } ?? entries.firstIndex { $0.backend.isAvailable }
        if let index { entries[index].backend.send(command) }
    }

    private func reconcile() {
        guard consumers > 0 else { return }
        var winner: Int?
        var waiting = false
        let order = entries.indices.filter { entries[$0].source == preferred } + entries.indices.filter { entries[$0].source != preferred }
        for i in order {
            let backend = entries[i].backend
            if winner != nil || !backend.isAvailable {
                if started.remove(i) != nil { backend.stop() }
                latest[i] = nil
                continue
            }
            if !started.contains(i) {
                started.insert(i)
                backend.start { [weak self] snapshot in self?.received(snapshot, from: i) }
            }
            if let snapshot = latest[i] { winner = i; current = snapshot; currentSource = entries[i].source }
            // A later backend waits until this one has said something, so a slow first answer
            // doesn't wake AppleScript for nothing.
            else if !reported.contains(i) { waiting = true; break }
        }
        // While a preferred backend is still answering, keep showing what was playing instead of flashing empty.
        if winner == nil && !(waiting && current != nil) { current = nil; currentSource = nil }
        // Only a started backend that still has no track can say "permission": a playing one wins above it.
        let denied = current == nil && started.contains { entries[$0].backend.needsPermission }
        if denied != needsAutomationPermission { needsAutomationPermission = denied }
        refreshSources()
    }

    private func received(_ snapshot: NowPlayingSnapshot?, from index: Int) {
        guard consumers > 0, started.contains(index) else { return }
        reported.insert(index)
        latest[index] = snapshot
        reconcile()
    }

    private func refreshSources() {
        let available = entries.filter { $0.backend.isAvailable }.map(\.source)
        if available != sources { sources = available }
    }
}
