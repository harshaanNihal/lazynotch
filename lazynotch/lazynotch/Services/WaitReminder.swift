import Foundation

/// Which waiting sessions already hold a reminder this wait. A session stays armed until it stops waiting,
/// so one wait can never fire twice.
nonisolated struct WaitReminderBook: Equatable, Sendable {
    private(set) var armed: Set<String> = []

    mutating func reconcile(waiting: Set<String>) -> (arm: Set<String>, disarm: Set<String>) {
        let result = (arm: waiting.subtracting(armed), disarm: armed.subtracting(waiting))
        armed = waiting
        return result
    }

    /// Seconds until the reminder is due; zero when the wait is already longer than that.
    static func delay(since: Date, minutes: Int, now: Date) -> TimeInterval {
        max(0, since.addingTimeInterval(TimeInterval(minutes * 60)).timeIntervalSince(now))
    }
}

/// One timer per waiting session, none while nothing waits. The runner syncs it after every apply.
@MainActor
final class WaitReminder {
    static let shared = WaitReminder()

    private var book = WaitReminderBook()
    private var tasks: [String: Task<Void, Never>] = [:]

    func sync(waiting sessions: [SessionData], now: Date = Date()) {
        let enabled = AppSettings.waitReminderEnabled()
        let waiting = enabled ? sessions.filter { $0.task == .waiting && $0.waitingSince != nil } : []
        let change = book.reconcile(waiting: Set(waiting.map(\.id)))
        for id in change.disarm {
            tasks.removeValue(forKey: id)?.cancel()
        }
        let minutes = AppSettings.waitReminderDelay().rawValue
        for session in waiting where change.arm.contains(session.id) {
            guard let since = session.waitingSince else { continue }
            let delay = WaitReminderBook.delay(since: since, minutes: minutes, now: now)
            let id = session.id
            tasks[id] = Task { [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                self?.fire(id, minutes: minutes)
            }
        }
    }

    /// The policy decides whether Focus, mute or a focused terminal quiets it.
    private func fire(_ id: String, minutes: Int) {
        tasks[id] = nil
        guard let session = SessionStore.shared.sortedSessions.first(where: { $0.id == id }), session.task == .waiting else { return }
        AttentionDelivery.deliver(.reminder(minutes: minutes), session: session)
    }
}
