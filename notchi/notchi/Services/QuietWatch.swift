import Foundation
import Observation

/// Which mid-turn sessions have gone quiet. The "last seen" stamp lives here, not in session state: it changes on every
/// transcript tick, and session state is persisted and observed.
nonisolated struct QuietWatchBook: Equatable, Sendable {
    private var seen: [String: Date] = [:]
    /// Sessions whose current quiet stretch has already been announced; a stamp ends the stretch.
    private var announced: Set<String> = []

    /// A hook event or transcript observation: the session is alive, so any quiet stretch is over.
    mutating func stamp(_ id: String, now: Date) {
        seen[id] = now
        announced.remove(id)
    }

    /// Keeps only the mid-turn sessions; one first met mid-turn (restored, or just started) counts as seen now.
    mutating func reconcile(midTurn: Set<String>, now: Date) {
        seen = seen.filter { midTurn.contains($0.key) }
        for id in midTurn where seen[id] == nil { seen[id] = now }
        announced.formIntersection(midTurn)
    }

    /// Seconds of silence per quiet session.
    func quiet(threshold: TimeInterval, now: Date) -> [String: TimeInterval] {
        seen.compactMapValues { now.timeIntervalSince($0) >= threshold ? now.timeIntervalSince($0) : nil }
    }

    /// The sessions that crossed the threshold since the last call: once per quiet stretch.
    mutating func takeNewlyQuiet(threshold: TimeInterval, now: Date) -> [String] {
        let fresh = Set(quiet(threshold: threshold, now: now).keys).subtracting(announced)
        announced.formUnion(fresh)
        return fresh.sorted()
    }

    /// The earliest moment anything changes: a session reaching the threshold, or a quiet one's next whole minute.
    func nextWake(threshold: TimeInterval, now: Date) -> Date? {
        seen.values.map { stamp -> Date in
            let age = now.timeIntervalSince(stamp)
            guard age >= threshold else { return stamp.addingTimeInterval(threshold) }
            return stamp.addingTimeInterval(threshold + (((age - threshold) / 60).rounded(.down) + 1) * 60)
        }.min()
    }

    /// "Bash 5m" while a tool is in flight, "quiet 5m" otherwise.
    static func word(tool: String?, elapsed: TimeInterval) -> String {
        let minutes = Int(elapsed / 60)
        if let tool { return String(localized: "\(tool) \(minutes)m") }
        return String(localized: "quiet \(minutes)m")
    }
}

/// One one-shot timer for the earliest deadline, none while nothing is mid-turn. The runner stamps on every event
/// and syncs after every apply.
@MainActor
@Observable
final class QuietWatch {
    static let shared = QuietWatch()

    /// Session id to its quiet word, for the flock strip. Written only when a word changes.
    private(set) var words: [String: String] = [:]

    @ObservationIgnored private var book = QuietWatchBook()
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var scheduledFor: Date?

    func stamp(_ id: String, now: Date = Date()) {
        book.stamp(id, now: now)
        if words[id] != nil { words[id] = nil }
    }

    func sync(
        sessions: [SessionData],
        minutes: Int = AppSettings.quietWatchDelay().rawValue,
        now: Date = Date(),
        deliver: (SessionData, String) -> Void = { session, word in
            AttentionDelivery.deliver(.quiet(word: word), session: session)
        }
    ) {
        // Only a turn still in progress qualifies: never waiting, finished, idle or compacting. A silent mid-turn session
        // is marked `.sleeping` by the 300 s idle timer while still processing, which is exactly the stall this watches for.
        let midTurn = minutes > 0 ? sessions.filter { $0.isProcessing && ($0.task == .working || $0.task == .sleeping) } : []
        book.reconcile(midTurn: Set(midTurn.map(\.id)), now: now)
        let threshold = TimeInterval(minutes * 60)

        let quiet = minutes > 0 ? book.quiet(threshold: threshold, now: now) : [:]
        var next: [String: String] = [:]
        for session in midTurn {
            guard let elapsed = quiet[session.id] else { continue }
            next[session.id] = QuietWatchBook.word(tool: session.runningToolName, elapsed: elapsed)
        }
        if next != words { words = next }
        for id in book.takeNewlyQuiet(threshold: threshold, now: now) {
            if let session = midTurn.first(where: { $0.id == id }), let word = next[id] { deliver(session, word) }
        }
        schedule(wake: minutes > 0 ? book.nextWake(threshold: threshold, now: now) : nil)
    }

    private func schedule(wake: Date?) {
        guard wake != scheduledFor else { return }
        timer?.cancel()
        scheduledFor = wake
        guard let wake else { timer = nil; return }
        timer = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, wake.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            self?.scheduledFor = nil
            self?.sync(sessions: SessionStore.shared.sortedSessions)
        }
    }
}
