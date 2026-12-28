import Foundation
import Observation

/// Which alert card shows under the closed notch, and for how long. `AttentionPolicy` decides whether one may show at all.
@MainActor
@Observable
final class AlertCardController {
    static let shared = AlertCardController()

    /// Finished and failed cards stay 7 seconds; needs-you keeps the readout's own 8.
    nonisolated static let finishDwell: TimeInterval = 7
    /// How long a card stays once the pointer has left it.
    nonisolated static let graceAfterPointer: TimeInterval = 1

    private(set) var current: EarReadout?

    @ObservationIgnored private var queue = EarQueue()
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private let panelManager: NotchPanelManager

    init(panelManager: NotchPanelManager = .shared) { self.panelManager = panelManager }

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    /// False when the panel would not make room for it, so the ears can say it instead.
    @discardableResult
    func offer(_ card: EarReadout, now: Date = Date()) -> Bool {
        // Cards the panel or the player closed are over; they must not come back behind a new one.
        if !panelManager.isCard { queue = EarQueue() }
        guard panelManager.showCard() else { return false }
        queue = queue.offering(card, holdFinishes: false, now: now)
        apply(now: now)
        return true
    }

    /// Answered, or gone: a needs-you card has nothing left to say.
    func resolveNeedsYou(sessionId: String, now: Date = Date()) {
        guard current != nil else { return }
        queue = queue.resolvingNeedsYou(sessionId: sessionId, now: now)
        apply(now: now)
    }

    func dismiss() {
        queue = EarQueue()
        apply(now: Date())
    }

    /// The timer's turn, split out so tests need no clock. A card under the pointer stays.
    func tick(now: Date) {
        // Something else took the notch (the panel opened, the player, a call): the cards are over.
        guard panelManager.isCard else { return dismiss() }
        if let current, current.until <= now, panelManager.isPointerOnCard { return schedule(after: Self.graceAfterPointer) }
        queue = queue.ticked(now: now)
        apply(now: now)
    }

    private func apply(now: Date) {
        current = queue.current
        tickTask?.cancel()
        guard let current else { return panelManager.hideCard() }
        schedule(after: max(0, current.until.timeIntervalSince(now)) + 0.02)
    }

    private func schedule(after seconds: TimeInterval) {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.tick(now: Date())
        }
    }
}
