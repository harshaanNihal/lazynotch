import AppKit
import Foundation
import Observation

nonisolated struct Clip: Identifiable, Equatable, Sendable {
    let url: URL
    let name: String
    let createdAt: Date

    var id: URL { url }
}

/// Watches the user's screenshot folder via Spotlight and holds the newest clips in memory.
@MainActor
@Observable
final class ClipStore {
    static let shared = ClipStore()

    nonisolated static let limit = 12
    /// Where the screenshot folder comes from; a test swaps it.
    @ObservationIgnored var folderSource: () -> URL = ClipStore.currentFolder

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    private(set) var clips: [Clip] = []
    private(set) var hasUnseen = false
    /// The folder the page watches, set once `start()` has resolved it.
    private(set) var watchedFolder: URL?
    /// Why the watched folder can't be listed, so the empty page says so instead of telling the user to take a screenshot.
    private(set) var folderProblem: FolderProblem?

    enum FolderProblem: Equatable, Sendable {
        case missing
        case unreadable
    }

    /// Whether the folder can be listed. `list` stands in for the file system in tests; it throws when the folder can't be read.
    nonisolated static func folderProblem(
        for folder: URL,
        exists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) },
        list: (String) throws -> Void = { _ = try FileManager.default.contentsOfDirectory(atPath: $0) }
    ) -> FolderProblem? {
        guard exists(folder.path) else { return .missing }
        do { try list(folder.path) } catch { return .unreadable }
        return nil
    }

    @ObservationIgnored var isPageVisible = false
    @ObservationIgnored private var hidden: Set<URL> = []
    @ObservationIgnored private var knownURLs: Set<URL> = []
    @ObservationIgnored private var hasCompletedInitialGather = false
    @ObservationIgnored private var query: NSMetadataQuery?
    @ObservationIgnored private var observerTokens: [NSObjectProtocol] = []

    /// Resolves the macOS screenshot folder from com.apple.screencapture's `location`, falling back to `~/Desktop`.
    nonisolated static func screenshotFolder(defaultsLocation: String?, home: String) -> URL {
        let homeURL = URL(fileURLWithPath: home, isDirectory: true).standardizedFileURL
        guard let raw = defaultsLocation?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return homeURL.appendingPathComponent("Desktop", isDirectory: true)
        }
        if raw == "~" {
            return homeURL
        }
        if raw.hasPrefix("~/") {
            let relative = String(raw.dropFirst(2))
            return homeURL.appendingPathComponent(relative, isDirectory: true).standardizedFileURL
        }
        let expanded = raw.hasPrefix("~") ? (raw as NSString).expandingTildeInPath : raw
        return URL(fileURLWithPath: expanded, isDirectory: true).standardizedFileURL
    }

    /// Returns newest-first clips, deduped by URL, excluding session-hidden URLs, capped at `limit`.
    nonisolated static func merged(found: [Clip], hidden: Set<URL>, limit: Int = limit) -> [Clip] {
        guard limit > 0 else { return [] }
        let sorted = found.sorted { $0.createdAt > $1.createdAt }
        var seen = Set<URL>()
        var result: [Clip] = []
        result.reserveCapacity(min(sorted.count, limit))
        for clip in sorted {
            guard !hidden.contains(clip.url), seen.insert(clip.url).inserted else { continue }
            result.append(clip)
            if result.count == limit { break }
        }
        return result
    }

    /// How many of `clips` were taken today, for the page headline.
    nonisolated static func todayCount(_ clips: [Clip], now: Date = Date(), calendar: Calendar = .current) -> Int {
        clips.filter { calendar.isDate($0.createdAt, inSameDayAs: now) }.count
    }

    nonisolated static func relativeTime(from date: Date, to now: Date = Date()) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        if seconds < 60 { return String(localized: "now") }
        let (unit, perUnit): (Duration.UnitsFormatStyle.Unit, Int) =
            seconds < 3600 ? (.minutes, 60) : seconds < 86_400 ? (.hours, 3600) : (.days, 86_400)
        return Duration.seconds(seconds / perUnit * perUnit).formatted(.units(allowed: [unit], width: .narrow))
    }

    /// The folder macOS saves screenshots to right now (re-read from its preferences on each call).
    nonisolated static func currentFolder() -> URL {
        var folder = screenshotFolder(
            defaultsLocation: UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location"),
            home: NSHomeDirectory()
        )
        #if DEBUG
        // `NOTCHDECK_SCREENS_FOLDER=<dir>` points the page at another folder (an empty one shows the empty state), for screenshots.
        if let override = ProcessInfo.processInfo.environment["NOTCHDECK_SCREENS_FOLDER"] {
            folder = URL(fileURLWithPath: override, isDirectory: true)
        }
        #endif
        return folder
    }

    /// Called when the Screens page opens: if the screenshot folder was changed in macOS, watch the new one.
    /// A stopped store stays stopped, so an off Screens still costs nothing.
    func restartIfFolderChanged() {
        guard query != nil, let watched = watchedFolder, watched != folderSource() else { return }
        stop()
        start()
    }

    /// Starts the live Spotlight query on the main thread. Safe to call repeatedly.
    func start() {
        guard query == nil else { return }
        #if DEBUG
        // Capture mode never reads the owner's screenshot folder: generated neutral gradients stand in.
        if CaptureMode.isOn { return startCaptureSample() }
        #endif
        let folder = folderSource()
        watchedFolder = folder
        folderProblem = Self.folderProblem(for: folder)

        let metadataQuery = NSMetadataQuery()
        metadataQuery.predicate = NSPredicate(format: "kMDItemIsScreenCapture == 1")
        metadataQuery.sortDescriptors = [NSSortDescriptor(key: kMDItemFSCreationDate as String, ascending: false)]
        metadataQuery.searchScopes = [folder]
        metadataQuery.operationQueue = .main

        let finishToken = NotificationCenter.default.addObserver(
            forName: .NSMetadataQueryDidFinishGathering,
            object: metadataQuery,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.readQueryResults(isInitialGather: true)
            }
        }
        let updateToken = NotificationCenter.default.addObserver(
            forName: .NSMetadataQueryDidUpdate,
            object: metadataQuery,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.readQueryResults(isInitialGather: false)
            }
        }

        observerTokens = [finishToken, updateToken]
        query = metadataQuery
        metadataQuery.start()
    }

    /// Stops the Spotlight query and clears every clip from memory.
    func stop() {
        if let query {
            query.stop()
            self.query = nil
        }
        for token in observerTokens {
            NotificationCenter.default.removeObserver(token)
        }
        observerTokens.removeAll()
        clips = []
        watchedFolder = nil
        folderProblem = nil
        hidden.removeAll()
        knownURLs.removeAll()
        hasCompletedInitialGather = false
        hasUnseen = false
    }

    func hide(_ clip: Clip) {
        hidden.insert(clip.url)
        clips.removeAll { $0.url == clip.url }
    }

    /// Puts a hidden clip back where its date puts it.
    func unhide(_ clip: Clip) {
        guard hidden.remove(clip.url) != nil, !clips.contains(where: { $0.url == clip.url }) else { return }
        clips = (clips + [clip]).sorted { $0.createdAt > $1.createdAt }
    }

    func markSeen() {
        hasUnseen = false
    }

    func applyQueryResults(_ found: [Clip], isInitialGather: Bool) {
        let next = Self.merged(found: found, hidden: hidden, limit: Self.limit)
        if isInitialGather {
            hasCompletedInitialGather = true
        } else if hasCompletedInitialGather, !isPageVisible {
            if next.contains(where: { !knownURLs.contains($0.url) }) {
                hasUnseen = true
            }
        }
        knownURLs.formUnion(found.map(\.url))
        clips = next
    }

    private func readQueryResults(isInitialGather: Bool) {
        guard let query else { return }
        query.disableUpdates()
        defer { query.enableUpdates() }

        let scanLimit = min(query.resultCount, Self.limit + hidden.count + 12)
        var found: [Clip] = []
        found.reserveCapacity(scanLimit)

        for index in 0..<scanLimit {
            guard let item = query.result(at: index) as? NSMetadataItem,
                  let path = item.value(forAttribute: kMDItemPath as String) as? String else {
                continue
            }
            let url = URL(fileURLWithPath: path)
            let createdAt = (item.value(forAttribute: kMDItemFSCreationDate as String) as? Date) ?? .distantPast
            found.append(Clip(url: url, name: url.lastPathComponent, createdAt: createdAt))
        }

        applyQueryResults(found, isInitialGather: isInitialGather)
    }

    #if DEBUG
    /// Capture mode: six generated gradient images in a temp folder, newest first, shown as the page's clips.
    private func startCaptureSample() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("notchfly-capture-clips", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let hues: [CGFloat] = [0.58, 0.08, 0.33, 0.75, 0.50, 0.95]
        let now = Date()
        let found: [Clip] = hues.enumerated().map { index, hue in
            let url = folder.appendingPathComponent("Screenshot \(index + 1).png")
            if !FileManager.default.fileExists(atPath: url.path) { Self.writeSampleImage(hue: hue, to: url) }
            return Clip(url: url, name: url.lastPathComponent, createdAt: now.addingTimeInterval(-Double(index) * 5400))
        }
        watchedFolder = folder
        applyQueryResults(found, isInitialGather: true)
    }

    private static func writeSampleImage(hue: CGFloat, to url: URL) {
        let size = NSSize(width: 640, height: 400)
        let image = NSImage(size: size, flipped: false) { rect in
            NSGradient(
                starting: NSColor(hue: hue, saturation: 0.45, brightness: 0.85, alpha: 1),
                ending: NSColor(hue: hue, saturation: 0.7, brightness: 0.35, alpha: 1)
            )?.draw(in: rect, angle: 315)
            NSColor.white.withAlphaComponent(0.85).setFill()
            NSBezierPath(roundedRect: NSRect(x: 48, y: 232, width: 300, height: 120), xRadius: 12, yRadius: 12).fill()
            NSColor.white.withAlphaComponent(0.35).setFill()
            NSBezierPath(roundedRect: NSRect(x: 48, y: 48, width: 544, height: 150), xRadius: 12, yRadius: 12).fill()
            return true
        }
        guard let tiff = image.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
        try? png.write(to: url)
    }
    #endif
}
