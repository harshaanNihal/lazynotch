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

    /// A Focus run holds the reminder for good; the wait isn't re-armed.
    static func shouldFire(focusPhase: FocusPhase) -> Bool {
        !QuietFocus.shouldHold(phase: focusPhase, settingOn: true)
    }
}

/// One timer per waiting session, none while nothing waits. Fed from the same snapshots as the ears.
@MainActor
final class WaitReminder {
    static let shared = WaitReminder()

    private var book = WaitReminderBook()
    private var tasks: [String: Task<Void, Never>] = [:]

    func sync(waiting snapshots: [EarSessionSnapshot], now: Date = Date()) {
        let enabled = AppSettings.waitReminderEnabled()
        let waiting = enabled ? snapshots.filter { $0.task == .waiting && $0.waitingSince != nil } : []
        let change = book.reconcile(waiting: Set(waiting.map(\.id)))
        for id in change.disarm {
            tasks.removeValue(forKey: id)?.cancel()
        }
        let minutes = AppSettings.waitReminderDelay().rawValue
        for snapshot in waiting where change.arm.contains(snapshot.id) {
            guard let since = snapshot.waitingSince else { continue }
            let delay = WaitReminderBook.delay(since: since, minutes: minutes, now: now)
            tasks[snapshot.id] = Task { [weak self] in
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled else { return }
                self?.fire(snapshot, minutes: minutes)
            }
        }
    }

    private func fire(_ snapshot: EarSessionSnapshot, minutes: Int) {
        tasks[snapshot.id] = nil
        guard WaitReminderBook.shouldFire(focusPhase: FocusTimer.shared.phase) else { return }
        let session = SessionStore.shared.sortedSessions.first { $0.id == snapshot.id }
        EdgeGlowController.shared.trigger(.needsYou, session: session)
        // The sound already stays quiet while any terminal is in front, which covers the quiet-pane case.
        if let session {
            AttentionAnnouncer.shared.recordWaiting(session: session)
            SoundService.shared.playNotificationSound(sessionKey: session.sessionKey, isInteractive: session.isInteractive)
        }
        EarReadoutController.shared.remind(sessionId: snapshot.id, name: snapshot.name, minutes: minutes)
    }
}
