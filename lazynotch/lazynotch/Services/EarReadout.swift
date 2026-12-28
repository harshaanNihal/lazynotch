import AppKit
import Observation
import SwiftUI

/// One line the closed notch spells out in its ears: a project name on the left, a status word on the right.
nonisolated struct EarReadout: Equatable, Sendable {
    enum Status: Equatable, Sendable {
        case needsYou, done, failed, quiet

        /// Needs-you beats a failure, which beats a plain finish.
        var priority: Int {
            switch self {
            case .needsYou: 2
            case .failed: 1
            case .done: 0
            case .quiet: -1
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
    /// How long it shows; an alert card stays longer than a readout.
    let dwell: TimeInterval

    /// How long "needs you" holds before the ask replaces it.
    static let askDelay: TimeInterval = 1.5

    init(sessionId: String, name: String, status: Status, ask: String? = nil, isReminder: Bool = false, dwell: TimeInterval? = nil, now: Date) {
        self.dwell = dwell ?? status.dwell
        self.isReminder = isReminder
        self.sessionId = sessionId
        self.name = name
        self.status = status
        self.ask = status == .needsYou || status == .quiet ? ask : nil
        self.until = now.addingTimeInterval(self.dwell)
    }

    /// D3: while the agent waits, its name carries the needs-you amber, as the Flock's does. Amber means nothing else in the ear.
    var nameUsesNeedsYou: Bool { status == .needsYou }

    func nameColor(_ palette: ThemePalette) -> Color { nameUsesNeedsYou ? palette.bandNeedsYou : palette.bandInkSecondary }

    fileprivate func restamped(now: Date) -> EarReadout {
        EarReadout(sessionId: sessionId, name: name, status: status, ask: ask, isReminder: isReminder, dwell: dwell, now: now)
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
        case .quiet: String(localized: "quiet")
        }
    }

    /// The right ear's line: the status word, or the ask once it has taken over.
    static func statusLine(_ readout: EarReadout, showingAsk: Bool) -> String {
        showingAsk || readout.status == .quiet ? readout.ask ?? statusWord(readout.status) : statusWord(readout.status)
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

/// Shows what `AttentionPolicy` offers in the closed notch's ears.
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
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var askTask: Task<Void, Never>?
    @ObservationIgnored private var previewTask: Task<Void, Never>?
    @ObservationIgnored private let panelManager: NotchPanelManager
    @ObservationIgnored private let anyoneWaiting: () -> Bool
    @ObservationIgnored private let isQuiet: () -> Bool

    init(
        panelManager: NotchPanelManager = .shared,
        anyoneWaiting: @escaping () -> Bool = { SessionStore.shared.sortedSessions.contains { $0.task == .waiting } },
        isQuiet: @escaping () -> Bool = { CallQuiet.shared.isQuiet }
    ) {
        self.isQuiet = isQuiet
        self.panelManager = panelManager
        self.anyoneWaiting = anyoneWaiting
    }

    /// The policy chose this readout (live ears already checked). The closed notch alone shows it: an open or hovered panel,
    /// or a screen hidden for fullscreen, stays quiet.
    func offer(_ readout: EarReadout, now: Date = Date()) {
        guard !isSuppressed else { return }
        queue = queue.offering(readout, holdFinishes: false, now: now)
        apply(now: now)
    }

    /// The session stopped needing you, or is gone: its needs-you readout has nothing left to say.
    func resolveNeedsYou(sessionId: String, now: Date = Date()) {
        queue = queue.resolvingNeedsYou(sessionId: sessionId, now: tickTime(now))
        apply(now: now)
    }

    /// For the settings screen: collapses the panel, then plays "lazynotch · done" and "needs you". Skips the Live ears
    /// setting, hold-finishes and suppression, and touches no sound, glow or Focus state.
    func preview() {
        previewTask?.cancel()
        panelManager.collapse()
        previewTask = Task { [weak self] in
            // Let the panel finish closing so the ears widen from a settled notch.
            try? await Task.sleep(for: .milliseconds(450))
            for (status, hold) in [(EarReadout.Status.done, 2.2), (.needsYou, 3.0)] {
                guard !Task.isCancelled, let self else { return }
                let readout = EarReadout(sessionId: "preview", name: "lazynotch", status: status, now: Date())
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
        panelManager.isExpanded || panelManager.isCard || panelManager.isCollapsedHovered || panelManager.isHiddenForFullscreen
    }

    private func apply(now: Date) {
        // A readout is a name and words: none shows while quiet, the Settings preview included.
        if isQuiet() { queue = EarQueue() }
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
        guard let readout, AppSettings.liveEars, let text = Self.announcement(for: readout) else { return }
        AccessibilityNotification.Announcement(text).post()
    }

    /// Done, failed and the reminder are spoken from here. A plain needs-you is spoken once, by `AttentionAnnouncer`.
    static func announcement(for readout: EarReadout) -> String? {
        if readout.status == .needsYou, !readout.isReminder { return nil }
        let status = readout.isReminder || readout.status == .quiet ? readout.ask ?? EarLayout.statusWord(readout.status) : EarLayout.statusWord(readout.status)
        return "\(readout.name), \(status)"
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
        readout.status == .needsYou && !readout.isReminder && anyoneWaiting()
    }
}

#if DEBUG
extension EarReadoutController {
    /// Capture hook: shows a readout as if an agent had just changed state.
    func debugOffer(_ status: EarReadout.Status) {
        offerDebug(EarReadout(sessionId: "debug", name: "lighthouse", status: status, ask: ProcessInfo.processInfo.environment["NOTCHDECK_EAR_ASK"] == "1" ? "Allow Bash?" : nil, now: Date()))
    }
}
#endif
