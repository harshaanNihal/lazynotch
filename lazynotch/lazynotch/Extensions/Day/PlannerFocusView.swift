import AppKit
import SwiftUI

struct PlannerFocusView: View {
    private let timer = FocusTimer.shared
    private let quiet = QuietFocus.shared
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @Environment(\.cardPage) private var cardPage
    @State private var wakeCount = 0
    @State private var resetUndoVisible = false
    @State private var resetUndoTask: Task<Void, Never>?

    var body: some View {
        Group {
            if cardPage == nil { classic } else { cards }
        }
        .onAppear(perform: timer.refreshCompletedCount)
    }

    private var classic: some View {
        VStack(spacing: 4 * panelScale) {
            DayMasthead {
                PanelHeadline(headline)
            }

            HStack(spacing: 14 * panelScale) {
                kindPicker
                Spacer(minLength: 0)
                idleLengthPicker
            }

            clock(VStackLayout(spacing: 3 * panelScale))

            resetUndo

            controls

            Spacer(minLength: 2 * panelScale)

            river
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(.top, 2 * panelScale)
    }

    private var cards: some View {
        CardSplit {
            VStack(spacing: 10 * panelScale) {
                DayCardHead(title: headline)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14 * panelScale) {
                        kindPicker
                        Spacer(minLength: 0)
                        idleLengthPicker
                    }
                    VStack(alignment: .leading, spacing: 4 * panelScale) {
                        kindPicker
                        idleLengthPicker
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                clock(HStackLayout(spacing: 20 * panelScale))
                resetUndo
                controls
            }
        } side: {
            VStack(alignment: .leading, spacing: 6 * panelScale) {
                DaySideTitle(text: FocusMasthead.kicker(sessionsToday: timer.completedFocusSessionsToday))
                river
            }
        }
    }

    private var headline: String {
        FocusMasthead.headline(phase: timer.phase, selectedKind: timer.selectedKind, focusMinutes: timer.focusMinutes)
    }

    private var idleLengthPicker: some View {
        let shown = isIdle && timer.selectedKind == .focus
        return lengthPicker
            .opacity(shown ? 1 : 0)
            .disabled(!shown)
            .accessibilityHidden(!shown)
    }

    private var motionOff: Bool {
        isAnimationPaused || Motion.damping(motionStyle, reduceMotion: reduceMotion) == nil
    }

    private var timelineSchedule: AnimationTimelineSchedule {
        .animation(minimumInterval: motionOff ? 1.0 : 0.1, paused: !isRunning || isAnimationPaused)
    }

    private func clock(_ layout: some Layout) -> some View {
        TimelineView(timelineSchedule) { context in
            let remaining = timer.remaining(at: context.date)
            let animTime = motionOff ? 0 : context.date.timeIntervalSinceReferenceDate
            layout {
                ZStack {
                    fireflyDial(remaining: remaining, time: animTime, motionOff: motionOff)
                    creature(remaining: remaining)
                }
                .frame(width: 94 * panelScale, height: 94 * panelScale)

                Text(Self.clockString(remaining))
                    .panelFigure()
                    .foregroundColor(NightPalette.ink)
                    .accessibilityLabel(String(localized: "Time remaining"))
                    .accessibilityValue(Self.spokenRemaining(remaining))
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }

    @ViewBuilder
    private var resetUndo: some View {
        if resetUndoVisible && isIdle {
            UndoToast(text: "Focus reset", textWeight: .medium, undoLabel: String(localized: "Undo reset")) {
                resetUndoTask?.cancel()
                resetUndoVisible = false
                timer.undoReset()
            }
        }
    }

    private var river: some View {
        TimelineView(timelineSchedule) { context in
            let animTime = motionOff ? 0 : context.date.timeIntervalSinceReferenceDate
            sessionRiver(at: context.date, time: animTime, motionOff: motionOff)
        }
    }

    private var isIdle: Bool { timer.phase == .idle }

    private var isRunning: Bool {
        if case .running = timer.phase { true } else { false }
    }

    private var motionStyle: MotionStyle { ThemeStore.shared.resolved.motion }

    // MARK: - Firefly Dial

    private func fireflyDial(remaining: TimeInterval, time: TimeInterval, motionOff: Bool) -> some View {
        let palette = ThemeStore.shared.resolved.palette
        let totalMinutes = max(1, Int((timer.currentDuration / 60).rounded()))
        let elapsed = max(0, timer.currentDuration - remaining)
        let finishedMinutes = min(totalMinutes, Int(elapsed / 60))
        let currentMinute = min(totalMinutes - 1, finishedMinutes)
        let kind = timer.currentKind
        let running = isRunning
        let idle = isIdle

        return Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let ringRadius = min(size.width, size.height) / 2 - 5 * panelScale
            let baseDotRadius: CGFloat = (totalMinutes > 30 ? 1.85 : 2.5) * panelScale

            for index in 0..<totalMinutes {
                let angle = -.pi / 2 + (2 * .pi * Double(index) / Double(totalMinutes))
                let dotCenter = CGPoint(
                    x: center.x + cos(angle) * ringRadius,
                    y: center.y + sin(angle) * ringRadius
                )

                var dotRadius = baseDotRadius
                let dotColor: Color
                let activeColor = kind == .focus ? palette.aliveFill : palette.inkDim

                if idle {
                    dotColor = (timer.selectedKind == .focus ? palette.aliveFill : palette.inkDim).opacity(0.56)
                } else if remaining <= 0 {
                    dotColor = emptyTrack(palette).opacity(0.85)
                } else if index < currentMinute {
                    let behind = currentMinute - index
                    if behind == 1 {
                        dotColor = activeColor.opacity(0.38)
                    } else if behind == 2 {
                        dotColor = activeColor.opacity(0.18)
                    } else {
                        dotColor = emptyTrack(palette).opacity(0.85)
                    }
                } else if index == currentMinute {
                    if running {
                        let wave = motionOff ? 0.85 : (0.5 + 0.5 * sin(time * 2 * .pi / 1.8))
                        let scale = 1.05 + 0.32 * wave
                        let alpha = 0.72 + 0.28 * wave
                        let pulseColor = kind == .focus ? palette.aliveFill : palette.inkPrimary
                        let haloRadius = baseDotRadius * scale * 2.0
                        let haloRect = CGRect(
                            x: dotCenter.x - haloRadius,
                            y: dotCenter.y - haloRadius,
                            width: haloRadius * 2,
                            height: haloRadius * 2
                        )
                        context.fill(Path(ellipseIn: haloRect), with: .color(pulseColor.opacity(0.24 * wave)))
                        dotRadius = baseDotRadius * scale
                        dotColor = pulseColor.opacity(alpha)
                    } else {
                        dotRadius = baseDotRadius * 1.15
                        dotColor = palette.inkSecondary
                    }
                } else {
                    dotColor = activeColor.opacity(running ? 0.68 : 0.45)
                }

                let rect = CGRect(
                    x: dotCenter.x - dotRadius,
                    y: dotCenter.y - dotRadius,
                    width: dotRadius * 2,
                    height: dotRadius * 2
                )
                context.fill(Path(ellipseIn: rect), with: .color(dotColor))
            }
        }
        .accessibilityHidden(true)
    }

    /// The run's creature: its glow drains as the run goes, it dozes off in the last minute and pops awake when Focus ends.
    private func creature(remaining: TimeInterval) -> some View {
        let stepped = reduceMotion || motionStyle == .still
        let level = isIdle ? 1 : FocusCreature.glowLevel(
            elapsed: timer.currentDuration - remaining, duration: timer.currentDuration, stepped: stepped
        )
        let mood = FocusCreature.mood(phase: timer.phase, remaining: remaining)
        return GlowPet(mood: mood, size: 32 * panelScale, theme: timer.currentKind == .focus ? Self.dozingTheme : nil, revealRank: 0)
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

    /// A card can be the well's own colour, so an empty track there is a wash of ink instead.
    private func emptyTrack(_ palette: ThemePalette) -> Color {
        cardPage == nil ? palette.well : palette.inkPrimary.opacity(0.14)
    }

    // MARK: - Session River

    private func sessionRiver(at date: Date, time: TimeInterval, motionOff: Bool) -> some View {
        let layout = FocusRiverLayout.make(
            sessions: timer.sessionsToday,
            live: timer.liveSegment(at: date),
            held: quiet.held,
            now: date
        )
        let palette = ThemeStore.shared.resolved.palette
        let glowOn = ThemeStore.shared.resolved.glow != .off
        let trackHeight = 8 * panelScale
        let bankHeight = 11 * panelScale
        let creatureSize = 10 * panelScale
        let pop = Motion.pop(motionStyle, reduceMotion: reduceMotion)
        let transition: AnyTransition = pop != nil
            ? .asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity)
            : .opacity

        let focusText = String(localized: "\(layout.focusCount) focus")
        let breakText = Self.breakLegendText(layout.breakCount)
        let waitingText = String(localized: "\(layout.waitingCount) finished")

        return VStack(alignment: .leading, spacing: 4 * panelScale) {
            GeometryReader { geometry in
                let width = max(1, geometry.size.width)
                VStack(alignment: .leading, spacing: 2 * panelScale) {
                    // Bank above the strip holding Quiet Focus agents.
                    ZStack(alignment: .bottomLeading) {
                        ForEach(Self.placedHeldMarkers(layout.heldMarkers, width: width, creatureSize: creatureSize)) { placed in
                            GlowPet(mood: .idle, size: creatureSize, label: placed.marker.finish.name)
                                .offset(x: placed.x)
                                .transition(transition)
                        }
                    }
                    .frame(width: width, height: bankHeight, alignment: .bottomLeading)
                    .animation(pop, value: layout.heldMarkers.map(\.id))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(String(localized: "\(quiet.held.count) agents finished during Focus"))
                    .accessibilityValue(quiet.held.map { finish in
                        String(localized: "\(finish.name) finished at \(finish.finishedAt.formatted(date: .omitted, time: .shortened))")
                    }.joined(separator: ", "))
                    .accessibilityHidden(quiet.held.isEmpty)

                    // River track.
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: themedRadius(4.5 * panelScale), style: .continuous)
                            .fill(emptyTrack(palette))
                            .frame(width: width, height: trackHeight)

                        ForEach(layout.segments) { seg in
                            let startX = width * seg.startFraction
                            let segWidth = max(3 * panelScale, width * (seg.endFraction - seg.startFraction))
                            let clampedX = min(startX, max(0, width - segWidth))
                            let color = seg.kind == .focus ? palette.aliveFill.opacity(0.75) : palette.inkDim.opacity(0.68)
                            RoundedRectangle(cornerRadius: themedRadius(3.5 * panelScale), style: .continuous)
                                .fill(color)
                                .frame(width: segWidth, height: trackHeight)
                                .offset(x: clampedX)
                        }

                        if let live = layout.liveSegment {
                            let startX = width * live.startFraction
                            let segWidth = max(4 * panelScale, width * (live.endFraction - live.startFraction))
                            let clampedX = min(startX, max(0, width - segWidth))
                            let fillColor = live.isRunning
                                ? (live.kind == .focus ? palette.aliveFill.opacity(0.95) : palette.inkDim)
                                : palette.inkSecondary.opacity(0.6)
                            let pulse = motionOff ? 0.7 : (0.55 + 0.45 * sin(time * 2 * .pi / 1.8))
                            let edgeColor = live.isRunning
                                ? (live.kind == .focus ? palette.aliveInk : palette.inkPrimary)
                                : palette.inkSecondary
                            let edgeWidth = 2.5 * panelScale

                            RoundedRectangle(cornerRadius: themedRadius(3.5 * panelScale), style: .continuous)
                                .fill(fillColor)
                                .frame(width: segWidth, height: trackHeight)
                                .overlay(alignment: .trailing) {
                                    Capsule()
                                        .fill(edgeColor)
                                        .frame(width: edgeWidth, height: trackHeight + 3 * panelScale)
                                        .shadow(
                                            color: live.isRunning && glowOn ? edgeColor.opacity(0.8 * pulse) : .clear,
                                            radius: 4 * panelScale
                                        )
                                }
                                .offset(x: clampedX)
                        } else {
                            let tickWidth = 1.5 * panelScale
                            Capsule()
                                .fill(palette.inkSecondary.opacity(0.6))
                                .frame(width: tickWidth, height: trackHeight + 2 * panelScale)
                                .offset(x: min(max(0, width * layout.nowFraction - tickWidth * 0.5), max(0, width - tickWidth)))
                        }
                    }
                    .frame(width: width, height: trackHeight, alignment: .leading)
                }
            }
            .frame(height: bankHeight + trackHeight + 2 * panelScale)

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    // Pins the stack to the track's width, so each label's guide below centres it on its tick (fraction f),
                    // held inside the track at either end.
                    Color.clear.frame(width: geometry.size.width, height: 0)
                    ForEach(layout.axisLabels, id: \.fraction) { label in
                        let f = label.fraction
                        Text(label.text)
                            .panelAxisLabel()
                            .fixedSize()
                            .alignmentGuide(.leading) { -min(max(0, geometry.size.width * f - $0.width / 2), max(0, geometry.size.width - $0.width)) }
                    }
                }
            }
            .frame(height: 14 * panelScale)

            let focusKey = HStack(spacing: 4 * panelScale) {
                RoundedRectangle(cornerRadius: themedRadius(1.5 * panelScale), style: .continuous)
                    .fill(palette.aliveFill)
                    .frame(width: 6 * panelScale, height: 6 * panelScale)
                Text(focusText)
            }
            let breakKey = HStack(spacing: 4 * panelScale) {
                RoundedRectangle(cornerRadius: themedRadius(1.5 * panelScale), style: .continuous)
                    .fill(palette.inkDim)
                    .frame(width: 6 * panelScale, height: 6 * panelScale)
                Text(breakText)
            }
            let waitingKey = HStack(spacing: 4 * panelScale) {
                GlowPet(mood: .idle, size: 6 * panelScale)
                Text(waitingText)
            }
            // The keys stack where the line doesn't fit: the narrow side card.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6 * panelScale) {
                    focusKey
                    Text("·").foregroundColor(TerminalColors.dimmedText)
                    breakKey
                    Text("·").foregroundColor(TerminalColors.dimmedText)
                    waitingKey
                }
                VStack(alignment: .leading, spacing: 3 * panelScale) {
                    focusKey
                    breakKey
                    waitingKey
                }
            }
            .panelFont(size: 10) { $0.monospacedDigit() }
            .foregroundColor(TerminalColors.secondaryText)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: "Today's focus timeline: \(focusText), \(breakText), \(waitingText)"))
        }
    }

    // MARK: - Pickers & Controls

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
    }

    private var lengthPicker: some View {
        QuietTabs(
            items: FocusTimer.allowedFocusMinutes.map { QuietTabItem(id: $0, title: String(localized: "\($0)m")) },
            selection: Binding(get: { timer.focusMinutes }, set: { timer.focusMinutes = $0 }),
            size: .compact
        )
        .fixedSize()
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
                .keyboardShortcut(.space, modifiers: [])
            case .running:
                PanelTextAction(title: "Pause", icon: "pause.fill", role: .normal, hover: .well, action: timer.pause)
                    .keyboardShortcut(.space, modifiers: [])
            case .paused:
                PanelTextAction(title: "Resume", icon: "play.fill", role: .alive, hover: .well, action: timer.resume)
                    .keyboardShortcut(.space, modifiers: [])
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

    static func breakLegendText(_ count: Int) -> String {
        String(AttributedString(localized: "^[\(count) break](inflect: true)").characters)
    }

    private struct PlacedHeldMarker: Identifiable {
        let marker: FocusRiverLayout.HeldMarker
        let x: CGFloat
        var id: String { marker.id }
    }

    private static func placedHeldMarkers(
        _ markers: [FocusRiverLayout.HeldMarker],
        width: CGFloat,
        creatureSize: CGFloat
    ) -> [PlacedHeldMarker] {
        let sorted = markers.sorted { $0.fraction < $1.fraction }
        let minStep = creatureSize * 1.15
        let maxX = max(0, width - creatureSize)
        var xs = sorted.map { min(max(0, width * $0.fraction - creatureSize * 0.5), maxX) }
        for idx in xs.indices.dropFirst() {
            xs[idx] = min(max(xs[idx], xs[idx - 1] + minStep), maxX)
        }
        for idx in stride(from: xs.count - 2, through: 0, by: -1) {
            xs[idx] = max(0, min(xs[idx], xs[idx + 1] - minStep))
        }
        return zip(sorted, xs).map { PlacedHeldMarker(marker: $0, x: $1) }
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

/// Focus's masthead strings: the headline states the run, the kicker states today's tally.
@MainActor enum FocusMasthead {
    static func headline(
        phase: FocusPhase, selectedKind: FocusKind, focusMinutes: Int,
        locale: Locale = .autoupdatingCurrent, timeZone: TimeZone = .autoupdatingCurrent
    ) -> String {
        func clock(_ date: Date) -> String {
            date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: timeZone))
        }
        switch phase {
        case .idle:
            return selectedKind == .focus
                ? String(localized: "\(focusMinutes) minutes, ready")
                : String(localized: "\(FocusTimer.restMinutes) minute break, ready")
        case .running(let kind, let endsAt):
            return kind == .focus
                ? String(localized: "Focusing until \(clock(endsAt))")
                : String(localized: "On a break until \(clock(endsAt))")
        case .paused(_, let remaining):
            let total = Int(remaining.rounded(.up))
            return String(localized: "Paused with \(String(format: "%02d:%02d", total / 60, total % 60)) left")
        }
    }

    static func kicker(sessionsToday count: Int) -> String {
        count == 0
            ? String(localized: "No sessions yet today")
            : String(AttributedString(localized: "^[\(count) focus session](inflect: true) today").characters)
    }
}
