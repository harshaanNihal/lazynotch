import Foundation

/// A moment the user may need to hear about.
enum AttentionMoment: Equatable {
    case needsYou(ask: String?)                // entered .waiting
    case finished(failed: Bool, wasBusy: Bool) // .turnEnded
    case anotherRequest                        // a new permission request replaced the card while already waiting
    case reminder(minutes: Int)                // still waiting after the reminder delay
    case quiet(word: String)                   // a working agent went silent: a word, never a sound or glow
    case signal                                // a script or agent tool pushed a message: a chime, no session, no glow
    case focusReleased                         // Focus ended with finishes held
    case fullscreenReplay(failed: Bool)        // fullscreen ended with this finish held: glow and ear only, the chime already played
}

/// Everything `decide` may look at, gathered by `AttentionDelivery` from settings and live state.
struct AttentionContext {
    var isInteractive = true
    var soundSelected = true            // notificationSoundSelection != .none
    var isMuted = false
    var terminalFocused = false         // a terminal is in front and the setting keeps sound quiet then
    var focusHoldsFinishes = false      // QuietFocus.shouldHold(phase:settingOn:)
    var glow = EdgeGlowSettings()
    var liveEars = true
    var hiddenForFullscreen = false
    var alertCards = false              // the "Alert cards" switch, or the theme's own default
    var isQuiet = false                 // CallQuiet: in a call, or "Quiet now"
}

/// What to do about a moment. There is deliberately no "open the panel" field: attention never opens the panel. The most
/// it may do is drop a small card that leaves by itself and never takes the keyboard.
struct AttentionDecision: Equatable {
    var sound = false
    var glow: EarReadout.Status?        // fired through EdgeGlowController.fire (rate limit, pane check, display asleep)
    var ear: EarReadout.Status?         // offered to EarReadoutController (queue, dwell, suppression while open or hovered)
    var card: EarReadout.Status?        // offered to AlertCardController (queue, dwell, refused while the panel is open)
    var announce = false                // AttentionAnnouncer (grouping, 10 s cooldown)
    var holdFinish = false              // QuietFocus.hold
    var holdForFullscreen = false       // the glow was skipped under fullscreen: replay it when fullscreen ends
}

/// A finish whose glow and ear were skipped while fullscreen hid the notch.
struct FullscreenHeldFinish: Equatable {
    var sessionKey: ProviderSessionKey
    var failed: Bool
    var turnEndedAt: Date?
    /// When it was put on hold, so an old one can be dropped.
    var heldAt = Date()
}

/// What `AttentionPolicy.replays` needs to know about a held finish's session right now.
struct HeldSessionState: Equatable {
    var isFinished: Bool                // idle or asleep after the turn: not working, compacting or waiting
    var turnEndedAt: Date?
}

/// Whether to interrupt the user is decided here and only here. Whether a device can or should repeat
/// (sound cooldown, glow rate limit, ear queue, announcer grouping, the focused-pane check) stays in the device.
enum AttentionPolicy {
    static func decide(_ moment: AttentionMoment, _ context: AttentionContext) -> AttentionDecision {
        var decision = AttentionDecision()
        let audible = context.isInteractive && context.soundSelected && !context.isMuted && !context.terminalFocused
        // Focus holds cards as it holds finishes.
        func card(_ status: EarReadout.Status) -> EarReadout.Status? {
            context.alertCards && !context.focusHoldsFinishes && !context.hiddenForFullscreen ? status : nil
        }
        func glow(_ status: EarReadout.Status) -> EarReadout.Status? {
            context.glow.shouldFire(status, isMuted: context.isMuted, holdFinishes: context.focusHoldsFinishes) ? status : nil
        }

        switch moment {
        case .needsYou:
            decision.sound = audible
            decision.glow = glow(.needsYou)
            decision.ear = context.liveEars ? .needsYou : nil
            decision.card = card(.needsYou)
            decision.announce = true            // a fresh wait is always announced once, interactive or not

        case .anotherRequest:
            decision.sound = audible
            decision.card = card(.needsYou)

        case .finished(let failed, let wasBusy):
            if context.isInteractive && context.focusHoldsFinishes {
                decision.holdFinish = true
            } else {
                decision.sound = audible
            }
            // A stop with nothing running keeps the chime and nothing else.
            guard wasBusy, !context.focusHoldsFinishes else { break }
            let status: EarReadout.Status = failed ? .failed : .done
            if context.hiddenForFullscreen {
                decision.holdForFullscreen = glow(status) != nil || context.liveEars || context.alertCards
            } else {
                decision.glow = glow(status)
            }
            decision.ear = context.liveEars ? status : nil
            decision.card = card(status)

        case .fullscreenReplay(let failed):
            // No sound: the chime played when the turn ended.
            guard !context.focusHoldsFinishes, !context.hiddenForFullscreen else { break }
            let status: EarReadout.Status = failed ? .failed : .done
            decision.glow = glow(status)
            decision.ear = context.liveEars ? status : nil
            decision.card = card(status)

        case .reminder:
            // A Focus run holds the reminder for good, whatever the hold-sounds setting says; the caller passes that in.
            guard !context.focusHoldsFinishes else { break }
            decision.sound = audible
            decision.glow = glow(.needsYou)
            decision.ear = context.liveEars ? .needsYou : nil
            decision.announce = context.isInteractive

        case .quiet:
            decision.ear = context.liveEars ? .quiet : nil

        case .signal:
            // Same hold as a finish: Focus keeps it quiet. It still shows as a pill.
            decision.sound = audible && !context.focusHoldsFinishes

        case .focusReleased:
            decision.sound = context.soundSelected && !context.isMuted && !context.terminalFocused
        }
        // Held for good, not replayed: no sound, and no ear readout or card since they carry a name and the ask.
        if context.isQuiet {
            decision.sound = false
            decision.ear = nil
            decision.card = nil
        }
        return decision
    }

    /// Adds a finish to the held list. Only the latest per session is kept.
    static func holding(_ held: [FullscreenHeldFinish], adding finish: FullscreenHeldFinish) -> [FullscreenHeldFinish] {
        held.filter { $0.sessionKey != finish.sessionKey } + [finish]
    }

    /// The held finishes worth replaying once fullscreen ends: the session is still finished (or failed) from the same
    /// turn. A session that started another turn, is waiting, or is gone has moved on.
    /// Anything held longer than `maxHeldAge` is dropped, since a glow for a long-gone finish is just noise.
    static let maxHeldAge: TimeInterval = 600

    static func replays(
        _ held: [FullscreenHeldFinish],
        now: Date = Date(),
        state: (ProviderSessionKey) -> HeldSessionState?
    ) -> [FullscreenHeldFinish] {
        held.filter { finish in
            guard now.timeIntervalSince(finish.heldAt) <= maxHeldAge,
                  let current = state(finish.sessionKey) else { return false }
            return current.isFinished && current.turnEndedAt != nil && current.turnEndedAt == finish.turnEndedAt
        }
    }
}

/// Gathers the context, asks the policy, and hands each answer to its device.
@MainActor
enum AttentionDelivery {
    static func context(for session: SessionData?, forReminder: Bool = false) -> AttentionContext {
        let soundSelected = AppSettings.notificationSoundSelection != .system(.none)
        return CaptureMode.neutral(AttentionContext(
            isInteractive: session?.isInteractive ?? true,
            soundSelected: soundSelected,
            isMuted: AppSettings.isMuted || !soundSelected,
            terminalFocused: SoundService.isSilencedByTerminal(
                quietWhenTerminalFocused: AppSettings.quietWhenTerminalFocused,
                isTerminalFocused: TerminalFocusDetector.isTerminalFocused
            ),
            focusHoldsFinishes: ExtensionID.day.isOn() && QuietFocus.shouldHold(
                phase: FocusTimer.shared.phase, settingOn: forReminder || AppSettings.holdSoundsDuringFocus
            ),
            glow: EdgeGlowSettings.load(),
            liveEars: AppSettings.liveEars,
            hiddenForFullscreen: NotchPanelManager.shared.isHiddenForFullscreen,
            alertCards: AppSettings.alertCards(),
            isQuiet: CallQuiet.shared.isQuiet
        ))
    }

    /// Finishes held while fullscreen hid the notch, newest per session.
    private(set) static var held: [FullscreenHeldFinish] = []
    private static var watching = false

    /// Fullscreen ended: replay what is still worth a glow and ear. Opening the panel counts as seeing them, so it drops the list.
    static func fullscreenCleared(store: SessionStore = .shared) {
        let pending = AttentionPolicy.replays(held) { key in
            store.session(for: key).map {
                HeldSessionState(isFinished: !$0.isProcessing && ($0.state.task == .idle || $0.state.task == .sleeping), turnEndedAt: $0.lastTurnEndedAt)
            }
        }
        held = []
        for finish in pending {
            if let session = store.session(for: finish.sessionKey) {
                deliver(.fullscreenReplay(failed: finish.failed), session: session, store: store)
            }
        }
    }

    private static func watchFullscreen() {
        guard !watching else { return }
        watching = true
        NotchPanelManager.shared.onFullscreenCleared = { fullscreenCleared() }
        NotificationCenter.default.addObserver(forName: .lazyNotchPanelExpansionDidChange, object: NotchPanelManager.shared, queue: .main) { _ in
            MainActor.assumeIsolated { if NotchPanelManager.shared.isExpanded { held = [] } }
        }
    }

    static func deliver(_ moment: AttentionMoment, session: SessionData, store: SessionStore = .shared) {
        var isReminder = false
        if case .reminder = moment { isReminder = true }
        var isFinish = false
        if case .finished = moment { isFinish = true }
        let decision = AttentionPolicy.decide(moment, context(for: session, forReminder: isReminder))
        let name = store.shortLabel(for: session)

        if decision.holdForFullscreen, case .finished(let failed, _) = moment {
            held = AttentionPolicy.holding(held, adding: FullscreenHeldFinish(sessionKey: session.sessionKey, failed: failed, turnEndedAt: session.lastTurnEndedAt, heldAt: Date()))
            watchFullscreen()
        }
        if let status = decision.glow { EdgeGlowController.shared.fire(status, session: session) }
        if decision.holdFinish { _ = QuietFocus.shared.holdIfFocusing(sessionKey: session.sessionKey, name: name, settingOn: true) }
        if decision.sound {
            let key = session.sessionKey
            if AppSettings.stayQuietInPane() {
                // Same promise as the glow: no sound while you are already in that agent's pane. The ear and card still show.
                Task { @MainActor in
                    if await FocusedPane.shouldStayQuiet(session: session) { return }
                    SoundService.shared.playNotificationSound(sessionKey: key, finished: isFinish)
                }
            } else {
                SoundService.shared.playNotificationSound(sessionKey: key, finished: isFinish)
            }
        }
        if decision.announce {
            var isNewWait = false
            if case .needsYou = moment { isNewWait = true }
            AttentionAnnouncer.shared.recordWaiting(session: session, isNewWait: isNewWait)
        }
        if let status = decision.card {
            var ask: String?
            if case .needsYou(let text) = moment { ask = text }
            let dwell = status == .needsYou ? nil : AlertCardController.finishDwell
            let card = EarReadout(sessionId: session.id, name: name, status: status, ask: ask, dwell: dwell, now: Date())
            if AppSettings.stayQuietInPane() {
                // Nothing drops over the agent you are already looking at; the ears still say it.
                Task { @MainActor in
                    let inPane = await FocusedPane.shouldStayQuiet(session: session)
                    // Answered while the pane was being looked up.
                    if status == .needsYou, session.task != .waiting { return }
                    // So may a call, Quiet, Focus or the switch have changed.
                    let now = AttentionPolicy.decide(moment, context(for: session, forReminder: isReminder))
                    if !inPane, now.card != nil, AlertCardController.shared.offer(card) { return }
                    sayInEars(now.ear, moment, session: session, name: name)
                }
                return
            }
            if AlertCardController.shared.offer(card) { return }
        }
        sayInEars(decision.ear, moment, session: session, name: name)
    }

    private static func sayInEars(_ status: EarReadout.Status?, _ moment: AttentionMoment, session: SessionData, name: String) {
        if let status {
            let readout: EarReadout
            switch moment {
            case .reminder(let minutes):
                readout = EarReadout(sessionId: session.id, name: name, status: status, ask: String(localized: "waiting \(minutes)m"), isReminder: true, now: Date())
            case .needsYou(let ask):
                let trimmed = ask?.trimmingCharacters(in: .whitespacesAndNewlines)
                readout = EarReadout(sessionId: session.id, name: name, status: status, ask: trimmed?.isEmpty == false ? trimmed : nil, now: Date())
            case .quiet(let word):
                readout = EarReadout(sessionId: session.id, name: name, status: status, ask: word, now: Date())
            default:
                readout = EarReadout(sessionId: session.id, name: name, status: status, now: Date())
            }
            EarReadoutController.shared.offer(readout)
        }
    }

    /// A signal arrived: one chime unless muted, in front of the terminal, or Focus is holding sounds.
    static func signalArrived() {
        if AttentionPolicy.decide(.signal, context(for: nil)).sound { SoundService.shared.playAlertSound() }
    }

    /// Focus ended with finishes held: one chime, no session to name.
    static func focusReleased(sessionKey: ProviderSessionKey) {
        if AttentionPolicy.decide(.focusReleased, context(for: nil)).sound {
            SoundService.shared.playNotificationSound(sessionKey: sessionKey)
        }
    }
}
