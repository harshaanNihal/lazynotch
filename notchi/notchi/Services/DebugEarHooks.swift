import Foundation

/// Debug-only capture hooks for the closed notch; both are inert in Release.
@MainActor
enum DebugEarHooks {
    /// `NOTCHDECK_RING_PCT=95` forces the ring to that percentage.
    static var ringContent: NotchContentView.CollapsedRingContent? {
        #if DEBUG
        ProcessInfo.processInfo.environment["NOTCHDECK_RING_PCT"].flatMap(Int.init).map { .percentage($0) }
        #else
        nil
        #endif
    }

    /// `NOTCHDECK_EAR=needsYou|done|failed` re-offers that readout from 1 s after launch, every 3 s for ~20 s.
    static func holdEarFromLaunchEnvironment() {
        #if DEBUG
        let statuses: [String: EarReadout.Status] = ["needsYou": .needsYou, "done": .done, "failed": .failed]
        seedWaitingAgentsForClosedNotch()
        seedFocusForClosedNotch()
        guard let raw = ProcessInfo.processInfo.environment["NOTCHDECK_EAR"], let status = statuses[raw] else { return }
        for step in 0..<7 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1 + Double(step) * 3) {
                EarReadoutController.shared.debugOffer(status)
            }
        }
        #endif
    }

    /// `NOTCHDECK_FOCUS_SAMPLE=running|paused` starts a 12:40 Focus run half a second after launch, for captures.
    private static func seedFocusForClosedNotch() {
        #if DEBUG
        guard let raw = ProcessInfo.processInfo.environment["NOTCHDECK_FOCUS_SAMPLE"], raw == "running" || raw == "paused" else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            FocusTimer.shared.start(.focus, duration: 12 * 60 + 40)
            if raw == "paused" { FocusTimer.shared.pause() }
        }
        #endif
    }

    /// `NOTCHDECK_DEMO=permissions` with no `NOTCHDECK_OPEN` route: the app delegate only seeds the demo agents when it opens a page,
    /// so the closed notch seeds them here, one second after launch.
    private static func seedWaitingAgentsForClosedNotch() {
        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        guard environment["NOTCHDECK_DEMO"] == "permissions", environment["NOTCHDECK_OPEN"] == nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            SessionStore.shared.seedDemoPermissionRequests()
            // `NOTCHDECK_DEMO_TASK=working` then sets the agents working, which is the "nobody needs you" closed notch.
            if environment["NOTCHDECK_DEMO_TASK"] == "working" {
                for session in SessionStore.shared.sessions.values { session.updateTask(.working) }
            }
        }
        #endif
    }
}
