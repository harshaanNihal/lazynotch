import Foundation

/// Ends sessions that lazyNotch started and that have sat idle for the time chosen in Dispatch's settings (off until then).
/// The conversation stays in Claude's own file, so one is a click away under Earlier sessions.
@MainActor
final class AgentSleeper {
    static let shared = AgentSleeper()
    nonisolated static let key = "dispatchSleepAfter"
    private nonisolated static let startedKey = "dispatchStartedAgents"
    private static let interval: Duration = .seconds(300)
    private static var isCreated = false

    private var task: Task<Void, Never>?

    private init() { Self.isCreated = true }

    nonisolated deinit {}

    nonisolated static func choice(in defaults: UserDefaults = .standard) -> SleepRetirement {
        defaults.string(forKey: key).flatMap(SleepRetirement.init(rawValue:)) ?? .never
    }

    /// Looks only while Dispatch and the setting are both on.
    static func sync(in defaults: UserDefaults = .standard) {
        if ExtensionID.dispatch.isOn(in: defaults), choice(in: defaults) != .never, !CaptureMode.isOn {
            shared.start()
        } else if isCreated {
            shared.stop()
        }
    }

    static func stopIfCreated() {
        if isCreated { shared.stop() }
    }

    private func start() {
        guard task == nil else { return }
        task = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.interval)
                guard !Task.isCancelled, let after = Self.choice().duration else { continue }
                await Self.sweep(after: after)
            }
        }
    }

    private func stop() {
        task?.cancel()
        task = nil
    }

    // MARK: Which sessions are ours

    /// Notes a session lazyNotch started or went on with. A background one is known by the first characters of its id.
    nonisolated static func remember(_ id: String, configDirectory: URL, in defaults: UserDefaults = .standard) {
        let entries = (defaults.stringArray(forKey: startedKey) ?? []).filter { !$0.hasPrefix(id) }
        defaults.set(Array((entries + ["\(id) \(configDirectory.path)"]).suffix(100)), forKey: startedKey)
    }

    nonisolated static func started(in defaults: UserDefaults = .standard) -> [(id: String, configDirectory: URL)] {
        (defaults.stringArray(forKey: startedKey) ?? []).compactMap { entry in
            let parts = entry.split(separator: " ", maxSplits: 1)
            // An empty or short id would match sessions that aren't ours.
            guard parts.count == 2, parts[0].count >= 8 else { return nil }
            return (String(parts[0]), URL(fileURLWithPath: String(parts[1]), isDirectory: true))
        }
    }

    // MARK: Ending them

    /// Ours, idle by Claude's own word (which counts a command still running as busy) and by lazyNotch's, for long enough.
    /// A session that can't be dated is left alone.
    nonisolated static func due(
        _ open: [BackgroundAgents.OpenSession], started: [String], after: TimeInterval, now: Date,
        isBusy: (String) -> Bool, lastActivity: (String) -> Date?
    ) -> [BackgroundAgents.OpenSession] {
        open.filter { session in
            session.isIdle && started.contains { session.id.hasPrefix($0) } && !isBusy(session.id)
                && lastActivity(session.id).map { now.timeIntervalSince($0) >= after } ?? false
        }
    }

    static func sweep(after: TimeInterval, in defaults: UserDefaults = .standard) async {
        let started = started(in: defaults)
        for config in Set(started.map(\.configDirectory)) {
            let ids = started.filter { $0.configDirectory == config }.map(\.id)
            for session in await due(in: config, ids: ids, after: after) {
                let known = SessionStore.shared.sortedSessions.first { $0.rawSessionId == session.id }
                guard await mayClose(session, known: known) else { continue }
                // Asked again, because the check above takes a moment and a prompt may have arrived.
                guard let now = await due(in: config, ids: [session.id], after: after).first, now.pid == session.pid,
                      !Task.isCancelled else { continue }
                await Task.detached { BackgroundAgents.end(now, configDirectory: config) }.value
            }
        }
    }

    /// Something may be half typed in a pane, so one that could be in front stays. Without a terminal there is no pane.
    static func mayClose(
        _ session: BackgroundAgents.OpenSession, known: SessionData?, isTerminalInFront: Bool = TerminalFocusDetector.isTerminalFocused()
    ) async -> Bool {
        if session.isBackground || !isTerminalInFront { return true }
        guard let known else { return false }
        return await FocusedPane.state(of: known) == .notFocused
    }

    private static func due(in config: URL, ids: [String], after: TimeInterval) async -> [BackgroundAgents.OpenSession] {
        let (open, written) = await Task.detached(priority: .utility) {
            let open = BackgroundAgents.openSessions(configDirectory: config)
            let ours = open.map(\.id).filter { id in ids.contains { id.hasPrefix($0) } }
            return (open, ours.reduce(into: [String: Date]()) { $0[$1] = PastSessions.lastWritten($1, configDirectory: config) })
        }.value
        let known = Dictionary(SessionStore.shared.sortedSessions.map { ($0.rawSessionId, $0) }) { first, _ in first }
        return due(
            open, started: ids, after: after, now: Date(),
            isBusy: { known[$0].map { !$0.isResting } ?? false },
            lastActivity: { id in
                [known[id]?.lastActivity, written[id]].compactMap { $0 }.max()
            }
        )
    }
}
