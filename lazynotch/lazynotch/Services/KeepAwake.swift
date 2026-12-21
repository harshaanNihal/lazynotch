import Foundation

/// Prevents idle system sleep (display sleep remains allowed) while at least one agent session is actively working,
/// with a short tail so brief gaps between tool calls do not flap the assertion.
@MainActor
final class KeepAwake {
    static let shared = KeepAwake()

    nonisolated static let tailDuration: TimeInterval = 2 * 60
    nonisolated static let staleAfter: TimeInterval = 60 * 60
    nonisolated static let pollInterval: TimeInterval = 30

    private var timer: Timer?
    private var lastWorkingAt: Date?
    private var activity: NSObjectProtocol?

    private init() {}

    func start() {
        guard timer == nil else { return }
        evaluate()
        timer = Timer.scheduledTimer(withTimeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.evaluate() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        lastWorkingAt = nil
        releaseAssertion()
    }

    nonisolated static func shouldHold(
        enabled: Bool,
        anyWorking: Bool,
        lastWorkingAt: Date?,
        now: Date
    ) -> Bool {
        guard enabled else { return false }
        if anyWorking { return true }
        guard let lastWorkingAt else { return false }
        let elapsed = now.timeIntervalSince(lastWorkingAt)
        return elapsed >= 0 && elapsed < tailDuration
    }

    /// A session whose agent process is monitored counts while it works, even through a long silent build
    /// (it ends when the process dies); one without a monitored process only within `staleAfter`.
    static func isSessionWorking(
        isProcessing: Bool,
        task: LazyNotchTask,
        lastActivity: Date,
        hasMonitoredProcess: Bool = false,
        now: Date
    ) -> Bool {
        guard task != .waiting else { return false }
        guard isProcessing || task == .working else { return false }
        if hasMonitoredProcess { return true }
        let elapsed = now.timeIntervalSince(lastActivity)
        return elapsed >= 0 && elapsed < staleAfter
    }

    private func evaluate(now: Date = Date()) {
        let enabled = UserDefaults.standard.bool(forKey: AppSettings.keepAwakeWhileAgentsWorkKey)
        // A session working on Devin's servers needs nothing from this Mac.
        let anyWorking = SessionStore.shared.sortedSessions.contains { session in
            session.devinCloudSession == nil && Self.isSessionWorking(
                isProcessing: session.isProcessing,
                task: session.task,
                lastActivity: session.lastActivity,
                hasMonitoredProcess: session.monitoredProcessId != nil,
                now: now
            )
        }
        if anyWorking {
            lastWorkingAt = now
        }
        if Self.shouldHold(enabled: enabled, anyWorking: anyWorking, lastWorkingAt: lastWorkingAt, now: now) {
            acquireAssertion()
        } else {
            releaseAssertion()
        }
    }

    private func acquireAssertion() {
        guard activity == nil else { return }
        activity = ProcessInfo.processInfo.beginActivity(
            options: .idleSystemSleepDisabled,
            reason: "lazyNotch: agents are working"
        )
    }

    private func releaseAssertion() {
        guard let activity else { return }
        ProcessInfo.processInfo.endActivity(activity)
        self.activity = nil
    }
}
