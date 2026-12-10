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
        guard let raw = ProcessInfo.processInfo.environment["NOTCHDECK_EAR"], let status = statuses[raw] else { return }
        for step in 0..<7 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1 + Double(step) * 3) {
                EarReadoutController.shared.debugOffer(status)
            }
        }
        #endif
    }
}
