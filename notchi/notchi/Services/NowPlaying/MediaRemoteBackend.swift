import AppKit

/// Parses `mediaremote-adapter` JSON lines (`stream --no-diff --micros`).
nonisolated enum MediaRemoteParser {
    static func snapshot(fromLine line: Data) -> NowPlayingSnapshot? {
        guard let root = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { return nil }
        // `stream` wraps the payload; `get` prints it bare.
        let payload = (root["payload"] as? [String: Any]) ?? root
        guard let title = payload["title"] as? String, !title.isEmpty else { return nil }
        let micros = { (key: String) in (payload[key] as? NSNumber).map { $0.doubleValue / 1_000_000 } }
        let bundle = (payload["parentApplicationBundleIdentifier"] as? String) ?? (payload["bundleIdentifier"] as? String)
        let rate = (payload["playbackRate"] as? NSNumber)?.doubleValue ?? 0
        let playing = (payload["playing"] as? Bool) ?? (rate > 0)
        return NowPlayingSnapshot(
            title: title,
            artist: payload["artist"] as? String ?? "",
            album: payload["album"] as? String ?? "",
            artworkData: (payload["artworkData"] as? String).flatMap { Data(base64Encoded: $0) },
            duration: micros("durationMicros"),
            elapsed: micros("elapsedTimeMicros"),
            timestamp: micros("timestampEpochMicros").map(Date.init(timeIntervalSince1970:)) ?? Date(),
            playbackRate: playing ? (rate > 0 ? rate : 1) : 0,
            isPlaying: playing,
            bundleIdentifier: bundle,
            appName: nil
        )
    }

    /// Adapter CLI arguments for a command (ids are MediaRemote's `MRCommand` values).
    static func arguments(for command: NowPlayingCommand) -> [String] {
        switch command {
        case .play: ["send", "0"]
        case .pause: ["send", "1"]
        case .togglePlayPause: ["send", "2"]
        case .next: ["send", "4"]
        case .previous: ["send", "5"]
        case .seek(let seconds): ["seek", String(Int(max(0, seconds) * 1_000_000))]
        }
    }
}

/// Restart pacing for the adapter: each quick exit waits longer (2s, 4s, 8s, 16s, 32s).
/// After `maxExits` in a row the budget is spent until `recordSuccess()` (a line of output arrived).
nonisolated struct MediaRemoteRestartBudget {
    static let maxExits = 5
    private(set) var exits = 0

    /// The wait before the next launch, or nil once the budget is spent.
    mutating func recordExit() -> Duration? {
        exits += 1
        guard exits <= Self.maxExits else { return nil }
        return .seconds(2 << (exits - 1))
    }

    mutating func recordSuccess() { exits = 0 }
}

/// System-wide Now Playing through the bundled mediaremote-adapter (BSD-3, see THIRD_PARTY.md).
/// It runs the adapter's perl script under `/usr/bin/perl`, which keeps Apple's MediaRemote entitlement.
@MainActor
final class MediaRemoteBackend: NowPlayingBackend {
    private var process: Process?
    private var onUpdate: (@MainActor (NowPlayingSnapshot?) -> Void)?
    private var buffer = Data()
    private var restartBudget = MediaRemoteRestartBudget()
    /// Set when the budget is spent: the adapter is skipped until then, and tried again after.
    private var failedUntil: Date?
    private static let failureCooldown: TimeInterval = 600
    private var restartTask: Task<Void, Never>?

    private let resources: (script: URL, framework: URL, guardScript: URL)?
    private var terminationObserver: NSObjectProtocol?

    init(bundle: Bundle = .main) {
        // The script wants a path ending in ".framework" whose binary sits inside it.
        // Xcode flattens resources, so link the bundled library into that shape in the caches folder.
        guard let script = bundle.url(forResource: "mediaremote-adapter", withExtension: "pl"),
              let guardScript = bundle.url(forResource: "notchfly-adapter-guard", withExtension: "pl"),
              let lib = bundle.url(forResource: "MediaRemoteAdapter", withExtension: "bin"),
              let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            resources = nil
            return
        }
        let framework = caches.appendingPathComponent("Notchfly/MediaRemoteAdapter.framework")
        let link = framework.appendingPathComponent("MediaRemoteAdapter")
        let fm = FileManager.default
        try? fm.createDirectory(at: framework, withIntermediateDirectories: true)
        if (try? fm.destinationOfSymbolicLink(atPath: link.path)) != lib.path {
            try? fm.removeItem(at: link)
            try? fm.createSymbolicLink(at: link, withDestinationURL: lib)
        }
        resources = fm.fileExists(atPath: link.path) ? (script, framework, guardScript) : nil
        terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.stop() } }
    }

    var isAvailable: Bool { resources != nil && (failedUntil.map { $0 <= Date() } ?? true) }

    func start(onUpdate: @escaping @MainActor (NowPlayingSnapshot?) -> Void) {
        guard isAvailable, process == nil else { return }
        self.onUpdate = onUpdate
        Task.detached(priority: .utility) { AdapterGuard.sweepOrphans() }
        launch()
    }

    func stop() {
        restartTask?.cancel()
        restartTask = nil
        if let process {
            process.terminationHandler = nil
            (process.standardOutput as? Pipe)?.fileHandleForReading.readabilityHandler = nil
            process.terminate()
        }
        process = nil
        onUpdate = nil
        buffer.removeAll()
    }

    func send(_ command: NowPlayingCommand) {
        guard let resources else { return }
        // One-shot sends keep the 5s timeout; they can't outlive the app by more than that.
        let args = [resources.script.path, resources.framework.path] + MediaRemoteParser.arguments(for: command)
        Task.detached(priority: .userInitiated) {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
            p.arguments = args
            p.standardOutput = FileHandle.nullDevice
            p.standardError = FileHandle.nullDevice
            guard (try? p.run()) != nil else { return }
            // Never hang on a stuck helper.
            DispatchQueue.global().asyncAfter(deadline: .now() + 5) { if p.isRunning { p.terminate() } }
            p.waitUntilExit()
        }
    }

    private func launch() {
        guard let resources else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        p.arguments = AdapterGuard.arguments(
            guardScript: resources.guardScript, appPID: getpid(), adapterScript: resources.script,
            framework: resources.framework, adapterArgs: ["stream", "--no-diff", "--micros", "--debounce=150"])
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        out.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty else { handle.readabilityHandler = nil; return }
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.consume(data) } }
        }
        p.terminationHandler = { [weak self] proc in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.terminated(proc) } }
        }
        do {
            try p.run()
            process = p
        } catch {
            failedUntil = Date().addingTimeInterval(Self.failureCooldown)
            onUpdate?(nil)
        }
    }

    private func consume(_ data: Data) {
        restartBudget.recordSuccess()
        failedUntil = nil
        buffer.append(data)
        while let newline = buffer.firstIndex(of: 0x0A) {
            let line = buffer.subdata(in: buffer.startIndex..<newline)
            buffer.removeSubrange(buffer.startIndex...newline)
            guard !line.isEmpty else { continue }
            var snapshot = MediaRemoteParser.snapshot(fromLine: line)
            if let id = snapshot?.bundleIdentifier {
                snapshot?.appName = NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.localizedName
            }
            onUpdate?(snapshot)
        }
    }

    private func terminated(_ proc: Process) {
        guard proc === process else { return }
        process = nil
        buffer.removeAll()
        onUpdate?(nil)
        guard let wait = restartBudget.recordExit() else {
            // Refused over and over: leave it to AppleScript for a while, then try again with a fresh budget.
            restartBudget = MediaRemoteRestartBudget()
            failedUntil = Date().addingTimeInterval(Self.failureCooldown)
            return
        }
        restartTask = Task { [weak self] in
            try? await Task.sleep(for: wait)
            guard !Task.isCancelled else { return }
            self?.launch()
        }
    }
}
