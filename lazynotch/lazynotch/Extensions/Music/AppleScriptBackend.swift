import AppKit

/// Pure helpers for the Music and Spotify AppleScript bridge.
nonisolated enum NowPlayingAppleScript {
    static let musicID = "com.apple.Music"
    static let spotifyID = "com.spotify.client"
    static let bundleIDs = [musicID, spotifyID]
    static let separator = "\u{1F}"
    static let maxArtworkBytes = 5_000_000

    static func appName(for bundleID: String) -> String { bundleID == spotifyID ? "Spotify" : "Music" }

    /// One line of fields joined by U+001F, or "stopped".
    static func infoScript(bundleID: String) -> String {
        let extra = bundleID == spotifyID ? " & s & (artwork url of t as text)" : ""
        // `is running` never launches the app; `tell application id` would.
        return """
        if application id "\(bundleID)" is running then
        tell application id "\(bundleID)"
            set st to player state as text
            if st is "stopped" then return "stopped"
            set t to current track
            set s to character id 31
            return st & s & (name of t as text) & s & (artist of t as text) & s & (album of t as text) & s & (duration of t as text) & s & (player position as text)\(extra)
        end tell
        else
        return "stopped"
        end if
        """
    }

    /// 1 s while a track plays, 5 s while a player is open but paused, 8 s when none is running.
    static func pollInterval(anyRunning: Bool, isPlaying: Bool) -> Duration {
        isPlaying ? .seconds(1) : anyRunning ? .seconds(5) : .seconds(8)
    }

    struct Parsed: Equatable, Sendable {
        var snapshot: NowPlayingSnapshot
        /// Spotify only.
        var artworkURL: URL?
    }

    static func parse(output: String?, bundleID: String, now: Date = Date()) -> Parsed? {
        guard let output, output != "stopped" else { return nil }
        let f = output.components(separatedBy: separator)
        guard f.count >= 6, !f[1].isEmpty else { return nil }
        let number = { (s: String) in Double(s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) }
        // Spotify reports duration in milliseconds, Music in seconds.
        let duration = number(f[4]).map { bundleID == spotifyID ? $0 / 1000 : $0 }
        let playing = f[0] == "playing"
        let url = f.count > 6 ? URL(string: f[6].replacingOccurrences(of: "http://", with: "https://")) : nil
        return Parsed(
            snapshot: NowPlayingSnapshot(
                title: f[1], artist: f[2], album: f[3], artworkData: nil,
                duration: duration.flatMap { $0 > 0 ? $0 : nil },
                elapsed: number(f[5]), timestamp: now,
                playbackRate: playing ? 1 : 0, isPlaying: playing,
                bundleIdentifier: bundleID, appName: appName(for: bundleID)
            ),
            artworkURL: url?.scheme == "https" ? url : nil
        )
    }

    /// True when a running player refused Automation (-1743) and no player gave a track: the empty state is a
    /// missing permission, not silence. A timeout or any other error is not a permission problem.
    static func needsPermission(outcomes: [TerminalBackends.AppleScriptOutcome], parsed: [Parsed]) -> Bool {
        parsed.isEmpty && outcomes.contains(where: \.isAutomationDenied)
    }

    /// Picks the playing app, else the first paused one.
    static func best(_ candidates: [NowPlayingSnapshot]) -> NowPlayingSnapshot? {
        candidates.first(where: \.isPlaying) ?? candidates.first
    }

    /// Script for a command, only for the two supported apps.
    static func commandScript(_ command: NowPlayingCommand, bundleID: String) -> String? {
        guard bundleIDs.contains(bundleID) else { return nil }
        let verb: String
        switch command {
        case .togglePlayPause: verb = "playpause"
        case .play: verb = "play"
        case .pause: verb = "pause"
        case .next: verb = "next track"
        case .previous: verb = "previous track"
        case .seek(let t): verb = "set player position to \(String(format: "%.2f", max(0, t)))"
        }
        return "if application id \"\(bundleID)\" is running then tell application id \"\(bundleID)\" to \(verb)"
    }

    /// Music only: writes `data of artwork 1` to `path` (raw JPEG/PNG), answers "ok".
    static func musicArtworkScript(path: String) -> String {
        """
        tell application id "\(musicID)" to set d to data of artwork 1 of current track
        set f to open for access POSIX file \(TerminalBackends.appleScriptLiteral(path)) with write permission
        try
            set eof of f to 0
            write d to f
            close access f
        on error
            try
                close access f
            end try
            return "error"
        end try
        return "ok"
        """
    }
}

/// Polls Music and Spotify: every second while playing, slower when idle (see `pollInterval`). Never launches them: an app that is not running is not asked.
@MainActor
final class AppleScriptBackend: NowPlayingBackend {
    private var task: Task<Void, Never>?
    private var onUpdate: (@MainActor (NowPlayingSnapshot?) -> Void)?
    private var current: NowPlayingSnapshot?
    private var artwork: (key: String, data: Data?)?
    private var artworkTask: Task<Void, Never>?
    private(set) var needsPermission = false

    private var nextInterval: Duration = .seconds(1)

    var isAvailable: Bool { true }

    func start(onUpdate: @escaping @MainActor (NowPlayingSnapshot?) -> Void) {
        guard task == nil else { return }
        self.onUpdate = onUpdate
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.poll()
                try? await Task.sleep(for: self?.nextInterval ?? .seconds(1))
            }
        }
    }

    func stop() {
        task?.cancel(); task = nil
        needsPermission = false
        artworkTask?.cancel(); artworkTask = nil
        onUpdate = nil
        current = nil
    }

    func send(_ command: NowPlayingCommand) {
        guard let id = current?.bundleIdentifier,
              let script = NowPlayingAppleScript.commandScript(command, bundleID: id) else { return }
        Task { [weak self] in
            _ = await Task.detached(priority: .userInitiated) { TerminalBackends.runAppleScript(script, timeout: 2) }.value
            await self?.poll()
        }
    }

    private func poll() async {
        let running = NowPlayingAppleScript.bundleIDs.filter {
            !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty
        }
        defer { nextInterval = NowPlayingAppleScript.pollInterval(anyRunning: !running.isEmpty, isPlaying: current?.isPlaying == true) }
        let polled: [(outcome: TerminalBackends.AppleScriptOutcome, parsed: NowPlayingAppleScript.Parsed?)] = await Task.detached(priority: .utility) {
            running.map { id in
                let outcome = TerminalBackends.runAppleScriptOutcome(NowPlayingAppleScript.infoScript(bundleID: id), timeout: 2)
                return (outcome, NowPlayingAppleScript.parse(output: outcome.value, bundleID: id))
            }
        }.value
        let results = polled.compactMap(\.parsed)
        guard !Task.isCancelled, onUpdate != nil else { return }
        needsPermission = NowPlayingAppleScript.needsPermission(outcomes: polled.map(\.outcome), parsed: results)
        guard var best = NowPlayingAppleScript.best(results.map(\.snapshot)) else {
            current = nil; onUpdate?(nil); return
        }
        let key = best.trackKey
        if artwork?.key != key {
            artwork = (key, nil)
            fetchArtwork(key: key, bundleID: best.bundleIdentifier ?? "", url: results.first { $0.snapshot.trackKey == key }?.artworkURL)
        }
        best.artworkData = artwork?.key == key ? artwork?.data : nil
        current = best
        onUpdate?(best)
    }

    private func fetchArtwork(key: String, bundleID: String, url: URL?) {
        artworkTask?.cancel()
        artworkTask = Task { [weak self] in
            let data = await Task.detached(priority: .utility) { () -> Data? in
                if bundleID == NowPlayingAppleScript.spotifyID {
                    guard let url else { return nil }
                    NetworkReceipts.note(url)
                    var req = URLRequest(url: url, timeoutInterval: 5)
                    req.cachePolicy = .returnCacheDataElseLoad
                    guard let (d, resp) = try? await URLSession.shared.data(for: req),
                          (resp as? HTTPURLResponse)?.statusCode == 200,
                          d.count <= NowPlayingAppleScript.maxArtworkBytes, NSImage(data: d) != nil else { return nil }
                    return d
                }
                let path = NSTemporaryDirectory() + "notchfly-np-\(UUID().uuidString)"
                defer { try? FileManager.default.removeItem(atPath: path) }
                guard TerminalBackends.runAppleScript(NowPlayingAppleScript.musicArtworkScript(path: path), timeout: 3) == "ok",
                      let d = try? Data(contentsOf: URL(fileURLWithPath: path)),
                      d.count <= NowPlayingAppleScript.maxArtworkBytes, NSImage(data: d) != nil else { return nil }
                return d
            }.value
            guard !Task.isCancelled, let self, self.artwork?.key == key else { return }
            self.artwork = (key, data)
            if var c = self.current, c.trackKey == key {
                c.artworkData = data
                self.current = c
                self.onUpdate?(c)
            }
        }
    }
}
