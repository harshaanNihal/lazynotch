import Foundation

nonisolated struct FocusRiverLayout: Equatable, Sendable {
    struct Segment: Identifiable, Equatable, Sendable {
        let id: String
        let kind: FocusKind
        let startFraction: Double
        let endFraction: Double
    }

    struct LiveSegment: Equatable, Sendable {
        let kind: FocusKind
        let isRunning: Bool
        let startFraction: Double
        let endFraction: Double
    }

    struct HeldMarker: Identifiable, Equatable, Sendable {
        let finish: HeldFinish
        let fraction: Double
        var id: String { finish.id }
    }

    /// A whole-hour axis label, `fraction` of the way along the window.
    struct AxisLabel: Equatable, Sendable {
        let text: String
        let fraction: Double
    }

    static let defaultStartHour = 9
    static let defaultEndHour = 18

    let windowStart: Date
    let windowEnd: Date
    let segments: [Segment]
    let liveSegment: LiveSegment?
    let nowFraction: Double
    let heldMarkers: [HeldMarker]
    let axisLabels: [AxisLabel]
    let focusCount: Int
    let breakCount: Int
    let waitingCount: Int

    /// Whole hours on multiples of a 1, 2, 3 or 4 hour step, the smallest that leaves 3 to 5 labels.
    private static func axisLabels(
        windowStart: Date, windowEnd: Date, calendar: Calendar, fraction: (Date) -> Double
    ) -> [AxisLabel] {
        func hours(step: Int) -> [Date] {
            var result: [Date] = []
            var date = calendar.dateInterval(of: .hour, for: windowStart)?.start ?? windowStart
            if date < windowStart { date = calendar.date(byAdding: .hour, value: 1, to: date) ?? windowEnd }
            while date <= windowEnd {
                let hour = calendar.component(.hour, from: date)
                if hour % step == 0 { result.append(date) }
                guard let next = calendar.date(byAdding: .hour, value: 1, to: date) else { break }
                date = next
            }
            return result
        }
        let dates = [1, 2, 3].map(hours(step:)).first { $0.count <= 5 } ?? hours(step: 4)
        return dates.map { AxisLabel(text: $0.formatted(Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone).hour(.defaultDigits(amPM: .narrow))), fraction: fraction($0)) }
    }

    static func make(
        sessions: [FocusSessionRecord],
        live: (start: Date, end: Date, kind: FocusKind, isRunning: Bool)?,
        held: [HeldFinish],
        now: Date,
        calendar: Calendar = .current
    ) -> FocusRiverLayout {
        let dayStart = calendar.startOfDay(for: now)
        let nextDayStart = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart.addingTimeInterval(24 * 3600)
        let baseStart = calendar.date(bySettingHour: defaultStartHour, minute: 0, second: 0, of: dayStart) ?? dayStart
        let baseEnd = calendar.date(bySettingHour: defaultEndHour, minute: 0, second: 0, of: dayStart) ?? nextDayStart

        var candidateDates: [Date] = []
        for session in sessions {
            candidateDates.append(session.start)
            candidateDates.append(session.end)
        }
        if let live {
            candidateDates.append(live.start)
            candidateDates.append(live.end)
        }
        for finish in held {
            candidateDates.append(finish.finishedAt)
        }

        var windowStart = baseStart
        var windowEnd = baseEnd
        for date in candidateDates {
            if date < windowStart {
                let floored = calendar.dateInterval(of: .hour, for: date)?.start ?? date
                windowStart = max(dayStart, min(windowStart, floored))
            }
            if date > windowEnd {
                let hourInterval = calendar.dateInterval(of: .hour, for: date)
                let ceiled = (hourInterval?.start == date) ? date : (hourInterval?.end ?? date)
                windowEnd = min(nextDayStart, max(windowEnd, ceiled))
            }
        }
        if windowEnd <= windowStart {
            windowEnd = baseEnd
        }

        let total = max(1, windowEnd.timeIntervalSince(windowStart))
        func fraction(for date: Date) -> Double {
            min(max(date.timeIntervalSince(windowStart) / total, 0), 1)
        }

        let mappedSegments = sessions.enumerated().map { index, session in
            let s = fraction(for: session.start)
            let e = max(s, fraction(for: session.end))
            return Segment(id: "\(index)-\(session.id)", kind: session.kind, startFraction: s, endFraction: e)
        }

        let mappedLive: LiveSegment? = live.map { item in
            let s = fraction(for: item.start)
            let e = max(s, fraction(for: item.end))
            return LiveSegment(kind: item.kind, isRunning: item.isRunning, startFraction: s, endFraction: e)
        }

        let mappedHeld = held.map { finish in
            HeldMarker(finish: finish, fraction: fraction(for: finish.finishedAt))
        }

        let labels = axisLabels(windowStart: windowStart, windowEnd: windowEnd, calendar: calendar, fraction: fraction(for:))

        return FocusRiverLayout(
            windowStart: windowStart,
            windowEnd: windowEnd,
            segments: mappedSegments,
            liveSegment: mappedLive,
            nowFraction: fraction(for: now),
            heldMarkers: mappedHeld,
            axisLabels: labels,
            focusCount: sessions.filter { $0.kind == .focus }.count,
            breakCount: sessions.filter { $0.kind == .rest }.count,
            waitingCount: held.count
        )
    }
}
