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
    /// What a needs-you agent is asking, like "Allow Bash?"; the right ear shows it after `askDelay`.
    let ask: String?
    let until: Date
    /// The wait reminder's "waiting 5m": it shows on the right ear in place of the ask, never as the count and ring.
    let isReminder: Bool

    /// How long "needs you" holds before the ask replaces it.
    static let askDelay: TimeInterval = 1.5

    init(sessionId: String, name: String, status: Status, ask: String? = nil, isReminder: Bool = false, now: Date) {
        self.isReminder = isReminder
        self.sessionId = sessionId
        self.name = name
        self.status = status
        self.ask = status == .needsYou ? ask : nil
        self.until = now.addingTimeInterval(status.dwell)
    }

    fileprivate func restamped(now: Date) -> EarReadout {
        EarReadout(sessionId: sessionId, name: name, status: status, ask: ask, isReminder: isReminder, now: now)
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
    /// The turn ended on a failed tool call.
    let failed: Bool
    /// The first pending question's text, when the session is waiting on one.
    var ask: String? = nil
    var waitingSince: Date? = nil

    /// A turn that hit an error and then carried on (a later reply) is not a failure.
    static func endedOnError(lastFinished: SessionEvent?, lastReplyAt: Date?, since: Date) -> Bool {
        guard let lastFinished, lastFinished.status == .error, lastFinished.timestamp >= since else { return false }
        return lastReplyAt.map { $0 <= lastFinished.timestamp } ?? true
    }
}

nonisolated enum EarTransitions {
    /// Newly needs you, or a turn that just ended. A session first seen mid-turn counts as new.
    static func readouts(previous: [String: EarSessionSnapshot], current: [EarSessionSnapshot], now: Date) -> [EarReadout] {
        current.compactMap { session in
            let before = previous[session.id]?.task
            if session.task == .waiting, before != .waiting {
                return EarReadout(sessionId: session.id, name: session.name, status: .needsYou, ask: session.ask, now: now)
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
            failed: Self.endedOnError(
                lastFinished: lastFinished,
                lastReplyAt: session.recentAssistantMessages.last?.timestamp,
                since: since
            ),
            ask: session.pendingQuestions.first.map { $0.question.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 },
            waitingSince: session.waitingSince
        )
    }
}

nonisolated enum EarLayout {
    /// The pack's face at the ear's size, heavy so the measure never undershoots the drawn bold needs-you text.
    @MainActor
    static var font: NSFont { ThemeStore.shared.resolved.typography.nsFont(size: readoutSize, weight: .heavy) }
    /// Measured from the frame: the shape's side sits `closedTop` (6pt) inside it, so this leaves 10pt of black beyond the text.
    static let outerInset: CGFloat = 16
    /// Points of tracking between status-line glyphs; `earText` draws it, `growth` measures it.
    static let statusTracking: CGFloat = 0.3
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

    /// The right ear's line: the status word, or the ask once it has taken over.
    static func statusLine(_ readout: EarReadout, showingAsk: Bool) -> String {
        showingAsk ? readout.ask ?? statusWord(readout.status) : statusWord(readout.status)
    }

    /// How far each side of the closed notch grows to hold the longer of the two lines.
    @MainActor
    static func growth(for readout: EarReadout, showingAsk: Bool = false, nameOnly: Bool = false) -> CGFloat {
        let attributes = [NSAttributedString.Key.font: font]
        let status = statusLine(readout, showingAsk: showingAsk)
        let name = (readout.name as NSString).size(withAttributes: attributes).width
        // The status line is drawn with `statusTracking` between every glyph.
        let widest = nameOnly ? name : max(name, (status as NSString).size(withAttributes: attributes).width + statusTracking * CGFloat(status.count))
        return min(maxGrowth, max(minGrowth, ceil(widest) + outerInset + innerInset))
    }
}

/// Watches sessions from the view layer and decides what the closed notch announces.
@MainActor
@Observable
final class EarReadoutController {
    static let shared = EarReadoutController()

    private(set) var current: EarReadout?
    /// True once a needs-you readout has handed the right ear over to its ask.
    private(set) var showsAsk = false
    /// The pointer is on the notch: the readout stays until it leaves, however long its dwell was.
    private(set) var isFrozen = false

    @ObservationIgnored private var queue = EarQueue()
    @ObservationIgnored private var previous: [String: EarSessionSnapshot]?
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var askTask: Task<Void, Never>?
    @ObservationIgnored private var previewTask: Task<Void, Never>?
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
            queue = queue.resolvingNeedsYou(sessionId: old.id, now: tickTime(now))
        }
        if AppSettings.liveEars, !isSuppressed {
            let holdFinishes = QuietFocus.shouldHold(phase: FocusTimer.shared.phase, settingOn: AppSettings.holdSoundsDuringFocus)
            for readout in EarTransitions.readouts(previous: before, current: sessions, now: now) {
                queue = queue.offering(readout, holdFinishes: holdFinishes, now: now)
            }
        }
        WaitReminder.shared.sync(waiting: sessions, now: now)
        apply(now: now)
    }

    /// The one reminder for an agent still waiting: the right ear reads "waiting 5m" in place of its ask.
    func remind(sessionId: String, name: String, minutes: Int, now: Date = Date()) {
        guard AppSettings.liveEars, !isSuppressed else { return }
        let readout = EarReadout(sessionId: sessionId, name: name, status: .needsYou, ask: String(localized: "waiting \(minutes)m"), isReminder: true, now: now)
        queue = queue.offering(readout, holdFinishes: false, now: now)
        apply(now: now)
    }

    /// For the settings screen: collapses the panel, then plays "notchi · done" and "needs you". Skips the Live ears
    /// setting, hold-finishes and suppression, and touches no sound, glow or Focus state.
    func preview() {
        previewTask?.cancel()
        panelManager.collapse()
        previewTask = Task { [weak self] in
            // Let the panel finish closing so the ears widen from a settled notch.
            try? await Task.sleep(for: .milliseconds(450))
            for (status, hold) in [(EarReadout.Status.done, 2.2), (.needsYou, 3.0)] {
                guard !Task.isCancelled, let self else { return }
                let readout = EarReadout(sessionId: "preview", name: "notchi", status: status, now: Date())
                queue = queue.offering(readout, holdFinishes: false, now: Date())
                apply(now: Date())
                try? await Task.sleep(for: .seconds(hold))
            }
            guard !Task.isCancelled, let self, current?.sessionId == "preview" else { return }
            cancel()
        }
    }

    fileprivate func offerDebug(_ readout: EarReadout) {
        queue = queue.offering(readout, holdFinishes: false, now: Date())
        apply(now: Date())
    }

    /// The pointer arrived: keep what is showing, so it can be read and clicked, until the pointer leaves or clicks.
    func freeze() {
        guard current != nil else { return }
        isFrozen = true
        tickTask?.cancel()
    }

    /// Expanding, a click, or the pointer leaving: the ears go back to normal at once.
    func cancel() {
        previewTask?.cancel()
        isFrozen = false
        queue = EarQueue()
        apply(now: Date())
    }

    /// A frozen readout never runs out, so nothing ticks it away while the pointer is on the notch.
    private func tickTime(_ now: Date) -> Date { isFrozen ? .distantPast : now }

    private var isSuppressed: Bool {
        panelManager.isExpanded || panelManager.isCollapsedHovered || panelManager.isHiddenForFullscreen
    }

    private func apply(now: Date) {
        queue = queue.ticked(now: tickTime(now))
        if current != queue.current {
            showsAsk = false
            scheduleAsk(for: queue.current)
            announce(queue.current)
        }
        current = queue.current
        publishGrowth()

        tickTask?.cancel()
        guard !isFrozen, let until = current?.until else { return }
        tickTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, until.timeIntervalSinceNow) + 0.02))
            guard !Task.isCancelled else { return }
            self?.apply(now: Date())
        }
    }

    /// A real needs-you keeps only its name line on the left (the count and ring speak for the right ear), so it needs no status width.
    private func publishGrowth() {
        guard let current else { return panelManager.setEarGrowth(0) }
        let nameOnly = drawsAsLabels(current)
        panelManager.setEarGrowth(EarLayout.growth(for: current, showingAsk: showsAsk, nameOnly: nameOnly), nameOnly: nameOnly)
    }

    /// The ears are visual only, so VoiceOver hears each new readout once, when it takes the notch.
    private func announce(_ readout: EarReadout?) {
        guard let readout, AppSettings.liveEars else { return }
        let status = readout.isReminder ? readout.ask ?? EarLayout.statusWord(readout.status) : EarLayout.statusWord(readout.status)
        AccessibilityNotification.Announcement("\(readout.name), \(status)").post()
    }

    private func scheduleAsk(for readout: EarReadout?) {
        askTask?.cancel()
        guard let readout, readout.ask != nil else { return }
        askTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(EarReadout.askDelay))
            guard !Task.isCancelled, let self, self.current == readout else { return }
            showsAsk = true
            publishGrowth()
        }
    }

    /// While an agent really waits, the ears show its count and the ring's percentage instead of the "needs you" text.
    /// The settings preview's made-up readout has no waiting agent behind it, so it keeps the text, and the wait reminder
    /// is the text.
    func drawsAsLabels(_ readout: EarReadout) -> Bool {
        readout.status == .needsYou && !readout.isReminder && previous?.values.contains { $0.task == .waiting } == true
    }
}

#if DEBUG
extension EarReadoutController {
    /// Capture hook: shows a readout as if an agent had just changed state.
    func debugOffer(_ status: EarReadout.Status) {
        offerDebug(EarReadout(sessionId: "debug", name: "notchi", status: status, ask: ProcessInfo.processInfo.environment["NOTCHDECK_EAR_ASK"] == "1" ? "Allow Bash?" : nil, now: Date()))
    }
}
#endif
