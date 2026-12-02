import SwiftUI

/// What the agenda ear shows: a running focus timer wins, then a meeting starting soon.
enum AgendaEarContent: Equatable {
    case focus(remaining: TimeInterval)
    case meeting(minutesAway: Int)

    static let meetingLookahead: TimeInterval = 15 * 60

    static func resolve(focusPhase: FocusPhase, focusRemaining: TimeInterval, eventStarts: [Date], now: Date) -> AgendaEarContent? {
        if case .running = focusPhase { return .focus(remaining: focusRemaining) }
        let next = eventStarts.filter { $0 > now && $0.timeIntervalSince(now) <= meetingLookahead }.min()
        return next.map { .meeting(minutesAway: max(1, Int(($0.timeIntervalSince(now) / 60).rounded(.up)))) }
    }
}

/// The closed-notch ear for focus and meetings; it shows `fallback` (the usage ring) when neither applies.
struct AgendaEar<Fallback: View>: View {
    let fallback: Fallback
    /// Shifts only the focus/meeting label; the fallback positions itself.
    var labelOffset: CGFloat = 0

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let timer = FocusTimer.shared
            let content = AgendaEarContent.resolve(
                focusPhase: timer.phase,
                focusRemaining: timer.remaining(at: context.date),
                eventStarts: PlannerStore.shared.events.map(\.start),
                now: context.date
            )
            switch content {
            case .focus(let remaining):
                label(String(format: "%d:%02d", Int(remaining) / 60, Int(remaining) % 60), color: NightPalette.glow)
            case .meeting(let minutes):
                // A meeting about to start needs you, so it takes the amber.
                label("\(minutes)m", color: minutes <= 5 ? NightPalette.needsYou : TerminalColors.secondaryText)
            case nil:
                fallback
            }
        }
        .task {
            // Keeps "next meeting" current while the panel stays closed.
            while !Task.isCancelled {
                await PlannerStore.shared.reloadInBackground()
                try? await Task.sleep(for: .seconds(300))
            }
        }
    }

    private func label(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .offset(x: labelOffset)
    }
}
