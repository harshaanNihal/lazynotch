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
    /// True while the panel is open: the focus or meeting label fades out like the ring and creature, so it never draws under the header buttons.
    var isHidden = false
    var fadeAnimation: Animation?

    @MainActor
    static func growth(labelWidth: CGFloat, fitWidth: CGFloat) -> CGFloat {
        // Half of the overflow reaches each side: the label is centred, shifted out by `labelOffset`, so grow by all of it.
        labelWidth > fitWidth ? ceil(labelWidth - fitWidth) + 2 : 0
    }

    @MainActor
    private static func width(of text: String, withGlyph: Bool) -> CGFloat {
        let font = NSFontManager.shared.convert(ThemeStore.shared.resolved.typography.nsFont(size: EarLayout.textSize), toHaveTrait: .boldFontMask)
        let digits = (text as NSString).size(withAttributes: [.font: font]).width
        // An 8pt glyph and the 2pt gap before the digits.
        return ceil(digits) + (withGlyph ? 10 : 0)
    }

    /// Seconds only matter while a focus timer runs (or just finished) or a meeting is near; otherwise a minute is plenty.
    static func tickInterval(focusActive: Bool, eventStarts: [Date], now: Date) -> TimeInterval {
        let meetingNear = eventStarts.contains { $0 > now && $0.timeIntervalSince(now) <= 3600 }
        return focusActive || meetingNear ? 1 : 60
    }

    var body: some View {
        // The outer minute clock re-picks the inner rate, so a meeting entering the hour switches to per-second ticks.
        TimelineView(.everyMinute) { outer in
            let timer = FocusTimer.shared
            let focusActive: Bool = {
                if case .running = timer.phase { return true }
                return timer.lastFocusCompletedAt.map { outer.date.timeIntervalSince($0) < 2 * AgendaEarContent.focusDoneDuration } ?? false
            }()
            let interval = Self.tickInterval(
                focusActive: focusActive, eventStarts: PlannerStore.shared.events.map(\.start), now: outer.date)
            content(every: interval, from: outer.date)
        }
        .task {
            // Keeps "next meeting" current while the panel stays closed.
            while !Task.isCancelled {
                await PlannerStore.shared.reloadInBackground()
                try? await Task.sleep(for: .seconds(300))
            }
        }
    }

    private func content(every interval: TimeInterval, from start: Date) -> some View {
        TimelineView(.periodic(from: start, by: interval)) { context in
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
            case .focus(let remaining): Self.width(of: IslandLayout.time(remaining), withGlyph: false)
            case .focusPaused(let remaining): Self.width(of: IslandLayout.time(remaining), withGlyph: true)
            case .meeting(let minutes): Self.width(of: meetingText(minutes), withGlyph: true)
            case .focusDone, nil: 0
            }
            let growth = Self.growth(labelWidth: widest, fitWidth: fitWidth)
            Group {
            switch content {
            case .focus(let remaining):
                let time = IslandLayout.time(remaining)
                label(time, color: palette.bandAlive)
                    .accessibilityLabel(String(localized: "Focus, \(time) left"))
            case .focusPaused(let remaining):
                let time = IslandLayout.time(remaining)
                HStack(spacing: 2) {
                    Image(systemName: "pause.fill")
                        .panelIcon(size: 8, weight: .bold)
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
                // Amber is for agents; an imminent meeting is only bolder. The glyph says "meeting", so "12m" isn't read as a timer.
                let color = minutes <= 5 ? palette.bandInk : palette.bandInkSecondary
                HStack(spacing: 2) {
                    Image(systemName: "calendar")
                        .panelIcon(size: 8, weight: .semibold)
                        .foregroundColor(color)
                    labelText(meetingText(minutes), color: color)
                }
                .offset(x: labelOffset)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(String(localized: "Next meeting in \(Duration.seconds(minutes * 60).formatted(.units(allowed: [.minutes], width: .wide)))"))
            case nil:
                fallback
            }
            }
            .opensNotchOnTap(hint: String(localized: "Opens lazyNotch"), enabled: content != nil)
            // The ring fallback fades itself; fading it here too would squash its fade.
            .opacity(content != nil && isHidden ? 0 : 1)
            .animation(fadeAnimation, value: isHidden)
            .onAppear { NotchPanelManager.shared.setAgendaGrowth(growth) }
            .onChange(of: growth) { _, new in NotchPanelManager.shared.setAgendaGrowth(new) }
            .onDisappear { NotchPanelManager.shared.setAgendaGrowth(0) }
        }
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
    }
}


extension View {
    /// A grown ear takes its own click (hit testing covers the grown width, `handleMouseDown` only the base band) and offers VoiceOver the same action.
    @ViewBuilder
    func opensNotchOnTap(hint: String, enabled: Bool = true) -> some View {
        if enabled {
            self.contentShape(Rectangle())
                .onTapGesture { NotchPanelManager.shared.openFromEarClick() }
                .accessibilityAddTraits(.isButton)
                .accessibilityHint(hint)
                .accessibilityAction { NotchPanelManager.shared.openFromEarClick() }
        } else {
            self
        }
    }
}
