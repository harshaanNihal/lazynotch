import AppKit
import Observation
import SwiftUI

/// One line the closed notch spells out in its ears: a project name on the left, a status word on the right.
nonisolated struct EarReadout: Equatable, Sendable {
    enum Status: Equatable, Sendable {
        case needsYou, done, failed

        /// Needs-you beats a failure, which beats a plain finish.
        var priority: Int {
            switch self {
            case .needsYou: 2
            case .failed: 1
            case .done: 0
            }
        }

        /// A needs-you readout is worth a longer look, but is capped so a blocked agent never pins the menu bar.
        var dwell: TimeInterval { self == .needsYou ? 8 : 4 }
    }

    let sessionId: String
    let name: String
    let status: Status
    let until: Date

    init(sessionId: String, name: String, status: Status, now: Date) {
        self.sessionId = sessionId
        self.name = name
        self.status = status
        self.until = now.addingTimeInterval(status.dwell)
    }

    fileprivate func restamped(now: Date) -> EarReadout {
        EarReadout(sessionId: sessionId, name: name, status: status, now: now)
    }
}

/// What is showing now, plus at most one more waiting behind it. Pure: every change returns a new value.
nonisolated struct EarQueue: Equatable, Sendable {
    private(set) var current: EarReadout?
    private(set) var next: EarReadout?

    func offering(_ readout: EarReadout, holdFinishes: Bool, now: Date) -> EarQueue {
        if holdFinishes && readout.status != .needsYou { return self }
        var queue = removing(sessionId: readout.sessionId).ticked(now: now)
        guard let shown = queue.current else {
            queue.current = readout
            return queue
        }
        if readout.status.priority > shown.status.priority {
            queue.next = Self.better(queue.next, shown)
            queue.current = readout
        } else {
            queue.next = Self.better(queue.next, readout)
        }
        return queue
    }

    /// Drops what has run out, then lets the waiting readout take its turn with a fresh timer.
    func ticked(now: Date) -> EarQueue {
        var queue = self
        if let current = queue.current, current.until <= now { queue.current = nil }
        if let next = queue.next, next.until <= now { queue.next = nil }
        if queue.current == nil, let next = queue.next {
            queue.current = next.restamped(now: now)
            queue.next = nil
        }
        return queue
    }

    /// The session stopped needing you, or is gone: its needs-you readout has nothing left to say.
    func resolvingNeedsYou(sessionId: String, now: Date) -> EarQueue {
        var queue = self
        if queue.current?.sessionId == sessionId, queue.current?.status == .needsYou { queue.current = nil }
        if queue.next?.sessionId == sessionId, queue.next?.status == .needsYou { queue.next = nil }
        return queue.ticked(now: now)
    }

    private func removing(sessionId: String) -> EarQueue {
        var queue = self
        if queue.current?.sessionId == sessionId { queue.current = nil }
        if queue.next?.sessionId == sessionId { queue.next = nil }
        return queue
    }

    private static func better(_ a: EarReadout?, _ b: EarReadout) -> EarReadout {
        guard let a else { return b }
        if a.status.priority != b.status.priority { return a.status.priority > b.status.priority ? a : b }
        return a.until >= b.until ? a : b
    }
}

nonisolated struct EarSessionSnapshot: Equatable, Sendable {
    let id: String
    let name: String
    let task: NotchiTask
    /// The turn's last finished tool call errored.
    let failed: Bool
}

nonisolated enum EarTransitions {
    /// Newly needs you, or a turn that just ended. A session first seen mid-turn counts as new.
    static func readouts(previous: [String: EarSessionSnapshot], current: [EarSessionSnapshot], now: Date) -> [EarReadout] {
        current.compactMap { session in
            let before = previous[session.id]?.task
            if session.task == .waiting, before != .waiting {
                return EarReadout(sessionId: session.id, name: session.name, status: .needsYou, now: now)
            }
            if session.task == .idle, before == .working || before == .compacting {
                return EarReadout(sessionId: session.id, name: session.name, status: session.failed ? .failed : .done, now: now)
            }
            return nil
        }
    }
}

extension EarSessionSnapshot {
    init(session: SessionData) {
        let since = session.promptSubmitTime ?? .distantPast
        let lastFinished = session.recentEvents.last { $0.status != .running }
        self.init(
            id: session.id,
            name: SessionStore.shared.shortLabel(for: session),
            task: session.task,
            failed: lastFinished.map { $0.status == .error && $0.timestamp >= since } ?? false
        )
    }
}

nonisolated enum EarLayout {
    /// The pack's face at the ear's size, bold so the measure never undershoots the drawn semibold text.
    @MainActor
    static var font: NSFont {
        let base = ThemeStore.shared.resolved.typography.nsFont(size: 10.5)
        return NSFontManager.shared.convert(base, toHaveTrait: .boldFontMask)
    }
    static let outerInset: CGFloat = 10
    static let innerInset: CGFloat = 8
    static let minGrowth: CGFloat = 54
    static let maxGrowth: CGFloat = 104

    static func statusWord(_ status: EarReadout.Status) -> String {
        switch status {
        case .needsYou: String(localized: "needs you")
        case .done: String(localized: "done")
        case .failed: String(localized: "failed")
        }
    }

    /// How far each side of the closed notch grows to hold the longer of the two lines.
    @MainActor
    static func growth(for readout: EarReadout) -> CGFloat {
        let attributes = [NSAttributedString.Key.font: font]
        let widest = max(
            (readout.name as NSString).size(withAttributes: attributes).width,
            (statusWord(readout.status) as NSString).size(withAttributes: attributes).width
        )
        return min(maxGrowth, max(minGrowth, ceil(widest) + outerInset + innerInset))
    }
}

/// Watches sessions from the view layer and decides what the closed notch announces.
@MainActor
@Observable
final class EarReadoutController {
    static let shared = EarReadoutController()

    private(set) var current: EarReadout?

    @ObservationIgnored private var queue = EarQueue()
    @ObservationIgnored private var previous: [String: EarSessionSnapshot]?
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private let panelManager: NotchPanelManager

    init(panelManager: NotchPanelManager = .shared) {
        self.panelManager = panelManager
    }

    /// Feed the latest sessions. The first call only takes a baseline, so launching never announces old state.
    func ingest(_ sessions: [EarSessionSnapshot], now: Date = Date()) {
        let before = previous
        previous = Dictionary(sessions.map { ($0.id, $0) }, uniquingKeysWith: { _, new in new })
        guard let before else { return }

        for old in before.values where previous?[old.id]?.task != .waiting {
            queue = queue.resolvingNeedsYou(sessionId: old.id, now: now)
        }
        if AppSettings.liveEars, !isSuppressed {
            let holdFinishes = QuietFocus.shouldHold(phase: FocusTimer.shared.phase, settingOn: AppSettings.holdSoundsDuringFocus)
            for readout in EarTransitions.readouts(previous: before, current: sessions, now: now) {
                queue = queue.offering(readout, holdFinishes: holdFinishes, now: now)
            }
        }
        apply(now: now)
    }

    /// Hover or expanding wins: the ears go back to normal at once.
    func cancel() {
        queue = EarQueue()
        apply(now: Date())
    }

    private var isSuppressed: Bool {
        panelManager.isExpanded || panelManager.isCollapsedHovered || panelManager.isHiddenForFullscreen
    }

    private func apply(now: Date) {
        queue = queue.ticked(now: now)
        current = queue.current
        panelManager.setEarGrowth(current.map(EarLayout.growth(for:)) ?? 0)

        tickTask?.cancel()
        guard let until = current?.until else { return }
        tickTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, until.timeIntervalSinceNow) + 0.02))
            guard !Task.isCancelled else { return }
            self?.apply(now: Date())
        }
    }
}
