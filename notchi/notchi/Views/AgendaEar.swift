import SwiftUI

/// What the agenda ear shows: a running focus timer wins, then an imminent meeting, then paused or recently completed focus.
nonisolated enum AgendaEarContent: Equatable {
    case focus(remaining: TimeInterval)
    case focusPaused(remaining: TimeInterval)
    case focusDone
    case meeting(minutesAway: Int)

    static let meetingLookahead: TimeInterval = 15 * 60
    static let focusDoneDuration: TimeInterval = 60

    static func resolve(
        focusPhase: FocusPhase,
        focusRemaining: TimeInterval,
        focusCompletedAt: Date? = nil,
        eventStarts: [Date],
        now: Date
    ) -> AgendaEarContent? {
        if case .running = focusPhase { return .focus(remaining: focusRemaining) }
        let next = eventStarts.filter { $0 > now && $0.timeIntervalSince(now) <= meetingLookahead }.min()
        if let next {
            return .meeting(minutesAway: max(1, Int((next.timeIntervalSince(now) / 60).rounded(.up))))
        }
        if case .paused = focusPhase { return .focusPaused(remaining: focusRemaining) }
        if let completedAt = focusCompletedAt {
            let elapsed = now.timeIntervalSince(completedAt)
            if elapsed >= 0 && elapsed < focusDoneDuration {
                return .focusDone
            }
        }
        return nil
    }
}

/// The closed-notch ear for focus and meetings; it shows `fallback` (the usage ring) when neither applies.
struct AgendaEar<Fallback: View>: View {
    let fallback: Fallback
    /// Shifts only the focus/meeting label; the fallback positions itself.
    var labelOffset: CGFloat = 0
    /// The widest label the ear holds in the black without growing; wider ones widen the closed notch instead of being cut.
    var fitWidth: CGFloat = .infinity

    @MainActor
    static func growth(labelWidth: CGFloat, fitWidth: CGFloat) -> CGFloat {
        // Half of the overflow reaches each side: the label is centred, shifted out by `labelOffset`, so grow by all of it.
        labelWidth > fitWidth ? ceil(labelWidth - fitWidth) + 2 : 0
    }

    @MainActor
    private static func width(of text: String, withPause: Bool) -> CGFloat {
        let font = NSFontManager.shared.convert(ThemeStore.shared.resolved.typography.nsFont(size: EarLayout.textSize), toHaveTrait: .boldFontMask)
        let digits = (text as NSString).size(withAttributes: [.font: font]).width
        return ceil(digits) + (withPause ? 8.5 : 0)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let timer = FocusTimer.shared
            let content = AgendaEarContent.resolve(
                focusPhase: timer.phase,
                focusRemaining: timer.remaining(at: context.date),
                focusCompletedAt: timer.lastFocusCompletedAt,
                eventStarts: PlannerStore.shared.events.map(\.start),
                now: context.date
            )
            let palette = ThemeStore.shared.resolved.palette
            let meetingText: (Int) -> String = { Duration.seconds($0 * 60).formatted(.units(allowed: [.minutes], width: .narrow)) }
            let widest: CGFloat = switch content {
            case .focus(let remaining): Self.width(of: Self.timeString(remaining), withPause: false)
            case .focusPaused(let remaining): Self.width(of: Self.timeString(remaining), withPause: true)
            case .meeting(let minutes): Self.width(of: meetingText(minutes), withPause: false)
            case .focusDone, nil: 0
            }
            let growth = Self.growth(labelWidth: widest, fitWidth: fitWidth)
            Group {
            switch content {
            case .focus(let remaining):
                let time = Self.timeString(remaining)
                label(time, color: palette.bandAlive)
                    .accessibilityLabel(String(localized: "Focus, \(time) left"))
            case .focusPaused(let remaining):
                let time = Self.timeString(remaining)
                HStack(spacing: 2) {
                    Image(systemName: "pause.fill")
                        .panelIcon(size: 6.5, weight: .bold)
                        .foregroundColor(palette.bandInkSecondary)
                    labelText(time, color: palette.bandInkSecondary)
                }
                .offset(x: labelOffset)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(String(localized: "Focus paused, \(time) remaining"))
            case .focusDone:
                Image(systemName: "checkmark")
                    .panelIcon(size: 10, weight: .semibold)
                    .foregroundColor(palette.bandAlive)
                    .offset(x: labelOffset)
                    .accessibilityLabel(String(localized: "Focus session complete"))
            case .meeting(let minutes):
                // Amber is for agents; an imminent meeting is only bolder.
                label(
                    meetingText(minutes),
                    color: minutes <= 5 ? palette.bandInk : palette.bandInkSecondary
                )
                .accessibilityLabel(String(localized: "Next meeting in \(Duration.seconds(minutes * 60).formatted(.units(allowed: [.minutes], width: .wide)))"))
            case nil:
                fallback
            }
            }
            .onAppear { NotchPanelManager.shared.setAgendaGrowth(growth) }
            .onChange(of: growth) { _, new in NotchPanelManager.shared.setAgendaGrowth(new) }
            .onDisappear { NotchPanelManager.shared.setAgendaGrowth(0) }
        }
        .task {
            // Keeps "next meeting" current while the panel stays closed.
            while !Task.isCancelled {
                await PlannerStore.shared.reloadInBackground()
                try? await Task.sleep(for: .seconds(300))
            }
        }
    }

    private static func timeString(_ remaining: TimeInterval) -> String {
        String(format: "%d:%02d", Int(remaining) / 60, Int(remaining) % 60)
    }

    private func label(_ text: String, color: Color) -> some View {
        labelText(text, color: color)
            .offset(x: labelOffset)
    }

    private func labelText(_ text: String, color: Color) -> some View {
        Text(text)
            .panelFont(size: EarLayout.textSize, weight: .semibold) { $0.monospacedDigit() }
            .foregroundColor(color)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
    }
}
