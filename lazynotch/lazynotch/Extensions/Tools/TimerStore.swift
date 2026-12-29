import AppKit
import SwiftUI

/// A timer or an alarm. One that has rung stays on the card until it is removed, so a missed one is still seen.
nonisolated struct ToolTimer: Codable, Identifiable, Equatable, Sendable {
    var id = UUID()
    var name: String
    var ends: Date
    var isAlarm: Bool
    var hasRung = false
}

/// What someone typed, as a timer: "10 tea" and "1h 20m bread" count down, "7:30 call" and "7pm" are a time of day.
nonisolated struct TimerPhrase: Equatable {
    var name: String
    var ends: Date
    var isAlarm: Bool

    static let longest: TimeInterval = 24 * 3600

    static func parse(_ text: String, now: Date = Date(), calendar: Calendar = .current) -> TimerPhrase? {
        let text = text.trimmingCharacters(in: .whitespaces)
        if let match = text.firstMatch(of: /^(at\s+)?(\d{1,2})(?:[:.](\d{2}))?\s*(am|pm)?(?:\s+(.*))?$/.ignoresCase()), match.1 != nil || match.3 != nil || match.4 != nil {
            guard var hour = Int(match.2), let minute = match.3.map({ Int($0) }) ?? 0, minute < 60 else { return nil }
            if let half = match.4?.lowercased() {
                guard (1...12).contains(hour) else { return nil }
                hour = hour % 12 + (half == "pm" ? 12 : 0)
            }
            guard hour < 24, let next = calendar.nextDate(after: now, matching: DateComponents(hour: hour, minute: minute, second: 0), matchingPolicy: .nextTime) else { return nil }
            return TimerPhrase(name: String(match.5 ?? "").trimmingCharacters(in: .whitespaces), ends: next, isAlarm: true)
        }
        // A number and its unit; the first number may stand alone, as minutes.
        var rest = Substring(text), seconds = 0.0, isFirst = true
        while let match = rest.prefixMatch(of: /\s*(\d{1,4})\s*(hours|hour|hrs|hr|h|minutes|minute|mins|min|m|seconds|second|secs|sec|s)?(?=\s|\d|$)/.ignoresCase()) {
            guard isFirst || match.2 != nil, let number = Double(match.1) else { break }
            seconds += number * (match.2.map { ["h": 3600, "m": 60, "s": 1][$0.lowercased().first ?? "m"] ?? 60 } ?? 60)
            rest = rest[match.range.upperBound...]
            isFirst = false
            if match.2 == nil { break }
        }
        guard seconds > 0, seconds <= longest else { return nil }
        return TimerPhrase(name: rest.trimmingCharacters(in: .whitespaces), ends: now.addingTimeInterval(seconds), isAlarm: false)
    }
}

@MainActor
@Observable
final class TimerStore {
    static let shared: TimerStore = {
        isCreated = true
        // Tests and captures never touch this Mac's own timers.
        let isPretend = NSClassFromString("XCTestCase") != nil || CaptureMode.isOn
        let store = TimerStore(defaults: isPretend ? UserDefaults(suiteName: "notchdeck-tests-timers") ?? .standard : .standard)
        if CaptureMode.isOn {
            store.timers = [ToolTimer(name: String(localized: "Tea"), ends: Date().addingTimeInterval(272), isAlarm: false)]
        }
        return store
    }()
    private(set) static var isCreated = false
    static let key = "toolTimers"

    /// Turning Timers off removes them; it never builds the store to do it.
    static func stopIfCreated() {
        guard isCreated else { return }
        chimes?.cancel()
        shared.timers = []
    }

    nonisolated deinit {}

    private(set) var timers: [ToolTimer] = [] {
        didSet {
            guard timers != oldValue else { return }
            defaults.setEncoded(timers.isEmpty ? nil : timers, forKey: Self.key)
            schedule()
        }
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let ring: @MainActor (ToolTimer) -> Void
    @ObservationIgnored private var next: Timer?
    @ObservationIgnored private var wake: NSObjectProtocol?

    init(defaults: UserDefaults = .standard, ring: @escaping @MainActor (ToolTimer) -> Void = TimerStore.ringAtNotch) {
        self.defaults = defaults
        self.ring = ring
    }

    /// Picks up what was set before the app closed. One that ended meanwhile rings now, except from longer ago than a day.
    func start(now: Date = Date()) {
        guard wake == nil else { return }
        timers = (defaults.decoded([ToolTimer].self, forKey: Self.key) ?? []).filter { now.timeIntervalSince($0.ends) < 24 * 3600 }
        // A timer doesn't fire while the Mac sleeps.
        wake = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        check(now: now)
    }

    func add(_ phrase: TimerPhrase) {
        timers = (timers + [ToolTimer(name: phrase.name, ends: phrase.ends, isAlarm: phrase.isAlarm)]).sorted { $0.ends < $1.ends }
    }

    func remove(_ id: ToolTimer.ID) {
        if timers.contains(where: { $0.id == id && $0.hasRung }) { Self.chimes?.cancel() }
        timers.removeAll { $0.id == id }
    }

    func check(now: Date = Date()) {
        let due = timers.filter { !$0.hasRung && $0.ends <= now }
        guard !due.isEmpty else { return schedule() }
        timers = timers.map { timer in
            var timer = timer
            if timer.ends <= now { timer.hasRung = true }
            return timer
        }
        due.forEach(ring)
    }

    private func schedule() {
        next?.invalidate()
        next = nil
        guard let ends = timers.filter({ !$0.hasRung }).map(\.ends).min() else { return }
        let timer = Timer(timeInterval: max(ends.timeIntervalSinceNow, 0.05), repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.check() } }
        // Common, so it also rings while a menu is open.
        RunLoop.main.add(timer, forMode: .common)
        next = timer
    }

    static func title(_ timer: ToolTimer) -> String {
        guard timer.name.isEmpty else { return timer.name }
        return timer.isAlarm ? String(localized: "Alarm") : String(localized: "Timer")
    }

    private static var chimes: Task<Void, Never>?

    /// Words beside the notch, and three chimes. In a call the words come without them.
    static func ringAtNotch(_ timer: ToolTimer) {
        ToolReadout.show("timer", name: title(timer), String(localized: "Time's up"), dwell: 20)
        AccessibilityNotification.Announcement(String(localized: "\(title(timer)): time's up")).post()
        chimes?.cancel()
        chimes = Task {
            for _ in 0..<3 where !Task.isCancelled && !CallQuiet.shared.isQuiet {
                SoundService.shared.playFocusChime()
                try? await Task.sleep(for: .seconds(1.5))
            }
        }
    }
}
