import AppKit
import SwiftUI

struct PlannerFocusView: View {
    private let timer = FocusTimer.shared
    private let quiet = QuietFocus.shared
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @State private var wakeCount = 0
    @State private var resetUndoVisible = false
    @State private var resetUndoTask: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 12) {
            kindPicker

            lengthPicker
                .opacity(isIdle && timer.selectedKind == .focus ? 1 : 0)
                .disabled(!(isIdle && timer.selectedKind == .focus))
                .accessibilityHidden(!(isIdle && timer.selectedKind == .focus))

            TimelineView(.animation(minimumInterval: 1, paused: !isRunning)) { context in
                let remaining = timer.remaining(at: context.date)
                VStack(spacing: 8) {
                    creature(remaining: remaining)

                    Text(Self.clockString(remaining))
                        .panelFont(size: 40, weight: .semibold, design: .serif, transform: { $0.monospacedDigit() })
                        .foregroundColor(NightPalette.ink)
                        .accessibilityLabel(String(localized: "Time remaining"))
                        .accessibilityValue(Self.spokenRemaining(remaining))
                        .accessibilityAddTraits(.updatesFrequently)

                    progressBar(fraction: 1 - remaining / timer.currentDuration)
                        .accessibilityHidden(true)
                        .overlay(alignment: .bottomLeading) { finishesOnBar }
                }
            }

            if resetUndoVisible && isIdle {
                UndoToast(text: "Focus reset", textWeight: .medium, undoLabel: String(localized: "Undo reset")) {
                    resetUndoTask?.cancel()
                    resetUndoVisible = false
                    timer.undoReset()
                }
            } else if let statusLabel {
                Text(statusLabel)
                    .panelKicker()
            }

            controls

            Spacer(minLength: 0)

            if timer.completedFocusSessionsToday > 0 {
                Text("^[\(timer.completedFocusSessionsToday) focus session](inflect: true) today")
                    .panelFont(size: 11) { $0.monospacedDigit() }
                    .foregroundColor(TerminalColors.secondaryText)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
        .onAppear(perform: timer.refreshCompletedCount)
    }

    private var isIdle: Bool { timer.phase == .idle }

    private var motionStyle: MotionStyle { ThemeStore.shared.resolved.motion }

    /// The run's creature: its glow drains as the run goes, it dozes off in the last minute and pops awake when Focus ends.
    private func creature(remaining: TimeInterval) -> some View {
        let stepped = reduceMotion || motionStyle == .still
        let level = isIdle ? 1 : FocusCreature.glowLevel(
            elapsed: timer.currentDuration - remaining, duration: timer.currentDuration, stepped: stepped
        )
        let mood = FocusCreature.mood(phase: timer.phase, remaining: remaining)
        return GlowPet(mood: mood, size: 44 * panelScale, theme: timer.currentKind == .focus ? Self.dozingTheme : nil, revealRank: 0)
            .environment(\.glowReveal, FocusCreature.revealProgress(forGlow: level))
            // It breathes only while the run goes; a waiting or paused timer holds it still.
            .environment(\.isAnimationPaused, isAnimationPaused || !isRunning)
            .keyframeAnimator(initialValue: 1.0, trigger: wakeCount) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                MoveKeyframe(1.28)
                CubicKeyframe(1, duration: 0.45)
            }
            .onChange(of: timer.lastFocusCompletedAt) { _, completedAt in
                guard completedAt != nil, Motion.pop(motionStyle, reduceMotion: reduceMotion) != nil else { return }
                wakeCount += 1
            }
            .accessibilityHidden(true)
    }

    /// The live theme with the resting colour set to the alive one, so the creature keeps its lime as its eyes close.
    private static var dozingTheme: ResolvedTheme {
        var theme = ThemeStore.shared.resolved
        theme.palette.inkDim = theme.palette.aliveFill
        return theme
    }

    /// Agents that finished during this run, resting on the bar where the run stood when each finished.
    @ViewBuilder
    private var finishesOnBar: some View {
        // The container stays for the whole run, so even the first finish plays its drop.
        if timer.currentKind == .focus, !isIdle {
            let size = 10 * panelScale
            let barWidth = 180 * panelScale
            let pop = Motion.pop(motionStyle, reduceMotion: reduceMotion)
            let transition: AnyTransition = pop != nil ? .asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity) : .opacity
            ZStack(alignment: .bottomLeading) {
                ForEach(quiet.held) { finish in
                    GlowPet(mood: .idle, size: size, label: finish.name)
                        .offset(x: barWidth * finish.barFraction(runDuration: timer.currentDuration) - size * 0.65, y: size * 0.17 - 3 * panelScale)
                        .transition(transition)
                }
            }
            .frame(width: barWidth, alignment: .bottomLeading)
            .animation(pop, value: quiet.held.map(\.id))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "\(quiet.held.count) agents finished during Focus"))
            .accessibilityValue(quiet.held.map { finish in
                String(localized: "\(finish.name) finished at \(finish.finishedAt.formatted(date: .omitted, time: .shortened))")
            }.joined(separator: ", "))
            .accessibilityHidden(quiet.held.isEmpty)
        }
    }

    private var isRunning: Bool {
        if case .running = timer.phase { true } else { false }
    }

    private func resetTimer() {
        timer.reset()
        resetUndoVisible = true
        resetUndoTask?.cancel()
        resetUndoTask = Task {
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled { resetUndoVisible = false }
        }
    }

    private var kindPicker: some View {
        let focusMinutes = isIdle || timer.currentKind != .focus ? timer.focusMinutes : Int((timer.currentDuration / 60).rounded())
        return QuietTabs(
            items: [
                QuietTabItem(id: FocusKind.focus, title: String(localized: "Focus · \(focusMinutes)m")),
                QuietTabItem(id: FocusKind.rest, title: String(localized: "Break · 5m")),
            ],
            selection: Binding(get: { timer.currentKind }, set: { timer.selectedKind = $0 }),
            size: .compact
        )
        .fixedSize()
        .disabled(!isIdle)
        .opacity(isIdle ? 1 : 0.5)
    }

    private var lengthPicker: some View {
        QuietTabs(
            items: FocusTimer.allowedFocusMinutes.map { QuietTabItem(id: $0, title: String(localized: "\($0)m")) },
            selection: Binding(get: { timer.focusMinutes }, set: { timer.focusMinutes = $0 }),
            size: .compact
        )
        .fixedSize()
    }

    private func progressBar(fraction: Double) -> some View {
        let barShape = RoundedRectangle(cornerRadius: themedRadius(1.5 * panelScale))
        return GeometryReader { geometry in
            ZStack(alignment: .leading) {
                barShape.fill(TerminalColors.subtleBackground)
                barShape
                    .fill(timer.currentKind == .focus ? NightPalette.glowInk : TerminalColors.secondaryText)
                    .frame(width: geometry.size.width * min(max(fraction, 0), 1))
            }
        }
        .frame(width: 180 * panelScale, height: 3 * panelScale)
    }

    /// Nothing while idle: the Start button already says it.
    private var statusLabel: LocalizedStringKey? {
        switch timer.phase {
        case .idle: nil
        case .running(let kind, _): kind == .focus ? "Focusing" : "On a break"
        case .paused: "Paused"
        }
    }

    @ViewBuilder
    private var controls: some View {
        HStack(spacing: 10 * panelScale) {
            switch timer.phase {
            case .idle:
                PanelTextAction(title: "Start", icon: "play.fill", role: .alive, hover: .well) {
                    resetUndoVisible = false
                    timer.start(timer.selectedKind)
                }
            case .running:
                PanelTextAction(title: "Pause", icon: "pause.fill", role: .normal, hover: .well, action: timer.pause)
            case .paused:
                PanelTextAction(title: "Resume", icon: "play.fill", role: .alive, hover: .well, action: timer.resume)
            }
            if timer.phase != .idle {
                PanelTextAction(
                    title: "5m",
                    icon: "plus",
                    role: .quiet,
                    hover: .well,
                    accessibilityLabel: String(localized: "Add 5 minutes")
                ) {
                    timer.extend(by: 5 * 60)
                }
                PanelTextAction(title: "Reset", icon: "arrow.counterclockwise", role: .quiet, hover: .well, action: resetTimer)
            }
        }
    }

    /// Whole minutes until the last one, so VoiceOver isn't re-reading every second.
    static func spokenRemaining(_ remaining: TimeInterval) -> String {
        let seconds = max(0, remaining)
        let rounded = seconds >= 60 ? (seconds / 60).rounded(.up) * 60 : seconds.rounded(.up)
        return Duration.seconds(rounded).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
    }

    private static func clockString(_ remaining: TimeInterval) -> String {
        let totalSeconds = Int(remaining.rounded(.up))
        return String(format: "%02d:%02d", totalSeconds / 60, totalSeconds % 60)
    }
}
