import Foundation
import Observation

/// One timed line of synced lyrics. An empty `text` marks an instrumental gap.
nonisolated struct LyricLine: Equatable, Sendable {
    let time: TimeInterval
    let text: String
}

/// The LRC format LRCLIB returns: `[mm:ss.xx] words`, a line may carry several stamps, `[ar:...]` tags are skipped.
nonisolated enum LRC {
    static func parse(_ text: String) -> [LyricLine] {
        var lines: [LyricLine] = []
        for raw in text.split(whereSeparator: \.isNewline) {
            var rest = Substring(raw)
            var stamps: [TimeInterval] = []
            while rest.hasPrefix("["), let close = rest.firstIndex(of: "]") {
                if let time = seconds(rest[rest.index(after: rest.startIndex)..<close]) { stamps.append(time) }
                rest = rest[rest.index(after: close)...]
            }
            let words = rest.trimmingCharacters(in: .whitespaces)
            lines += stamps.map { LyricLine(time: $0, text: words) }
        }
        return lines.sorted { $0.time < $1.time }
    }

    /// "01:23.45" → 83.45; anything else (a tag like "ar:Queen") → nil.
    private static func seconds(_ stamp: Substring) -> TimeInterval? {
        let parts = stamp.split(separator: ":")
        guard parts.count == 2, let minutes = Double(parts[0]), let secs = Double(parts[1]) else { return nil }
        return minutes * 60 + secs
    }

    /// The line being sung at `time`: the last one that has started, or nil before the first.
    static func currentIndex(in lines: [LyricLine], at time: TimeInterval) -> Int? {
        var low = 0, high = lines.count
        while low < high {
            let mid = (low + high) / 2
            if lines[mid].time <= time { low = mid + 1 } else { high = mid }
        }
        return low == 0 ? nil : low - 1
    }
}

/// Synced lyrics for the playing track, from lrclib.net. Only with "Show lyrics" on, and only for Music and Spotify:
/// a browser's "track" is a tab title, which never leaves the Mac. One lookup per track; a miss is remembered too.
@MainActor @Observable
final class LyricsService {
    static let shared = LyricsService(fetch: defaultFetch, isEnabled: {
        UserDefaults.standard.bool(forKey: AppSettings.showLyricsKey) || isSample
    })

    /// Lines per track key; an empty array means LRCLIB has no synced lyrics for it.
    private(set) var cache: [String: [LyricLine]] = [:]
    @ObservationIgnored private var inFlight: Set<String> = []
    @ObservationIgnored private let fetch: (NowPlayingSnapshot) async -> [LyricLine]?
    @ObservationIgnored private let isEnabled: () -> Bool

    init(fetch: @escaping (NowPlayingSnapshot) async -> [LyricLine]?, isEnabled: @escaping () -> Bool) {
        self.fetch = fetch
        self.isEnabled = isEnabled
    }

    static func isEligible(_ snapshot: NowPlayingSnapshot) -> Bool {
        [NowPlayingAppleScript.musicID, NowPlayingAppleScript.spotifyID].contains(snapshot.bundleIdentifier)
            && !snapshot.title.isEmpty && !snapshot.artist.isEmpty
    }

    /// The lines for this track once they have loaded; empty while loading, when off, or when there are none.
    func lines(for snapshot: NowPlayingSnapshot?) -> [LyricLine] {
        guard let snapshot, isEnabled() else { return [] }
        return cache[snapshot.trackKey] ?? []
    }

    /// Looks the track up once. Views call it from `.task(id: trackKey)`, so a skip cancels nothing that matters:
    /// the answer is cached under its own key.
    func load(_ snapshot: NowPlayingSnapshot?) async {
        guard let snapshot, isEnabled(), Self.isEligible(snapshot) else { return }
        let key = snapshot.trackKey
        guard cache[key] == nil, !inFlight.contains(key) else { return }
        inFlight.insert(key)
        defer { inFlight.remove(key) }
        // nil is a failed request: not cached, so the next time the track shows it is tried again.
        guard let lines = await fetch(snapshot) else { return }
        // ponytail: drop everything past 50 tracks; an LRU only if people keep the panel open for days.
        if cache.count >= 50 { cache.removeAll() }
        cache[key] = lines
    }

    private static var isSample: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["NOTCHDECK_MEDIA_SAMPLE"] == "1"
        #else
        false
        #endif
    }

    /// Capture mode and the test host never reach the network; the DEBUG sample player gets its own canned lines.
    private static func defaultFetch(_ snapshot: NowPlayingSnapshot) async -> [LyricLine]? {
        #if DEBUG
        if isSample { return LRC.parse(SampleNowPlayingBackend.lyrics) }
        #endif
        if CaptureMode.isOn || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return [] }
        return await fetchFromLRCLIB(snapshot)
    }

    nonisolated static func request(for snapshot: NowPlayingSnapshot) -> URLRequest? {
        var components = URLComponents(string: "https://lrclib.net/api/get")
        var query = [URLQueryItem(name: "track_name", value: snapshot.title), URLQueryItem(name: "artist_name", value: snapshot.artist)]
        if !snapshot.album.isEmpty { query.append(URLQueryItem(name: "album_name", value: snapshot.album)) }
        // LRCLIB matches within ±2 s of the length, which tells a live take from the studio one.
        if let duration = snapshot.duration, duration >= 1 { query.append(URLQueryItem(name: "duration", value: String(Int(duration.rounded())))) }
        components?.queryItems = query
        guard let url = components?.url else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 10)
        // LRCLIB asks clients to name themselves.
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        request.setValue("lazyNotch/\(version)", forHTTPHeaderField: "User-Agent")
        return request
    }

    private nonisolated static func fetchFromLRCLIB(_ snapshot: NowPlayingSnapshot) async -> [LyricLine]? {
        guard let request = request(for: snapshot) else { return nil }
        NetworkReceipts.note(request.url)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let status = (response as? HTTPURLResponse)?.statusCode else { return nil }
        if status == 404 { return [] }
        guard status == 200 else { return nil }
        struct Record: Decodable { let syncedLyrics: String? }
        guard let record = try? JSONDecoder().decode(Record.self, from: data) else { return nil }
        return LRC.parse(record.syncedLyrics ?? "")
    }
}
