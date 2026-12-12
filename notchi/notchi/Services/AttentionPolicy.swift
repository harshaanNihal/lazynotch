import Foundation

/// A moment the user may need to hear about.
enum AttentionMoment: Equatable {
    case needsYou(ask: String?)                // entered .waiting
    case finished(failed: Bool, wasBusy: Bool) // .turnEnded
    case anotherRequest                        // a new permission request replaced the card while already waiting
    case reminder(minutes: Int)                // still waiting after the reminder delay
    case focusReleased                         // Focus ended with finishes held
}

/// Everything `decide` may look at, gathered by `AttentionDelivery` from settings and live state.
struct AttentionContext {
    var isInteractive = true
    var soundSelected = true            // notificationSoundSelection != .none
    var isMuted = false
    var terminalFocused = false         // TerminalFocusDetector, synchronous
    var focusHoldsFinishes = false      // QuietFocus.shouldHold(phase:settingOn:)
    var glow = EdgeGlowSettings()
    var liveEars = true
    var hiddenForFullscreen = false
}

/// What to do about a moment. There is deliberately no "open the panel" field: attention never opens the panel.
struct AttentionDecision: Equatable {
    var sound = false
    var glow: EarReadout.Status?        // fired through EdgeGlowController.fire (rate limit, pane check, display asleep)
    var ear: EarReadout.Status?         // offered to EarReadoutController (queue, dwell, suppression while open or hovered)
    var announce = false                // AttentionAnnouncer (grouping, 10 s cooldown)
    var holdFinish = false              // QuietFocus.hold
}

/// Whether to interrupt the user is decided here and only here. Whether a device can or should repeat
/// (sound cooldown, glow rate limit, ear queue, announcer grouping, the focused-pane check) stays in the device.
enum AttentionPolicy {
    static func decide(_ moment: AttentionMoment, _ context: AttentionContext) -> AttentionDecision {
        var decision = AttentionDecision()
        let audible = context.isInteractive && context.soundSelected && !context.isMuted && !context.terminalFocused
        func glow(_ status: EarReadout.Status) -> EarReadout.Status? {
            context.glow.shouldFire(status, isMuted: context.isMuted, holdFinishes: context.focusHoldsFinishes) ? status : nil
        }

        switch moment {
        case .needsYou:
            decision.sound = audible
            decision.glow = glow(.needsYou)
            decision.ear = context.liveEars ? .needsYou : nil
            decision.announce = true            // a fresh wait is always announced once, interactive or not

        case .anotherRequest:
            decision.sound = audible

        case .finished(let failed, let wasBusy):
            if context.isInteractive && context.focusHoldsFinishes {
                decision.holdFinish = true
            } else {
                decision.sound = audible
            }
            // A stop with nothing running keeps the chime and nothing else.
            guard wasBusy, !context.focusHoldsFinishes else { break }
            let status: EarReadout.Status = failed ? .failed : .done
            if !context.hiddenForFullscreen { decision.glow = glow(status) }
            decision.ear = context.liveEars ? status : nil

        case .reminder:
            // A Focus run holds the reminder for good, whatever the hold-sounds setting says; the caller passes that in.
            guard !context.focusHoldsFinishes else { break }
            decision.sound = audible
            decision.glow = glow(.needsYou)
            decision.ear = context.liveEars ? .needsYou : nil
            decision.announce = context.isInteractive

        case .focusReleased:
            decision.sound = context.soundSelected && !context.isMuted && !context.terminalFocused
        }
        return decision
    }
}

/// Gathers the context, asks the policy, and hands each answer to its device.
@MainActor
enum AttentionDelivery {
    static func context(for session: SessionData?, forReminder: Bool = false) -> AttentionContext {
        let soundSelected = AppSettings.notificationSoundSelection != .system(.none)
        return AttentionContext(
            isInteractive: session?.isInteractive ?? true,
            soundSelected: soundSelected,
            isMuted: AppSettings.isMuted || !soundSelected,
            terminalFocused: TerminalFocusDetector.isTerminalFocused(),
            focusHoldsFinishes: QuietFocus.shouldHold(
                phase: FocusTimer.shared.phase, settingOn: forReminder || AppSettings.holdSoundsDuringFocus
            ),
            glow: EdgeGlowSettings.load(),
            liveEars: AppSettings.liveEars,
            hiddenForFullscreen: NotchPanelManager.shared.isHiddenForFullscreen
        )
    }

    static func deliver(_ moment: AttentionMoment, session: SessionData, store: SessionStore = .shared) {
        var isReminder = false
        if case .reminder = moment { isReminder = true }
        let decision = AttentionPolicy.decide(moment, context(for: session, forReminder: isReminder))
        let name = store.shortLabel(for: session)

        if let status = decision.glow { EdgeGlowController.shared.fire(status, session: session) }
        if decision.holdFinish { _ = QuietFocus.shared.holdIfFocusing(sessionKey: session.sessionKey, name: name, settingOn: true) }
        if decision.sound { SoundService.shared.playNotificationSound(sessionKey: session.sessionKey) }
        if decision.announce {
            var isNewWait = false
            if case .needsYou = moment { isNewWait = true }
            AttentionAnnouncer.shared.recordWaiting(session: session, isNewWait: isNewWait)
        }
        if let status = decision.ear {
            let readout: EarReadout
            switch moment {
            case .reminder(let minutes):
                readout = EarReadout(sessionId: session.id, name: name, status: status, ask: String(localized: "waiting \(minutes)m"), isReminder: true, now: Date())
            case .needsYou(let ask):
                let trimmed = ask?.trimmingCharacters(in: .whitespacesAndNewlines)
                readout = EarReadout(sessionId: session.id, name: name, status: status, ask: trimmed?.isEmpty == false ? trimmed : nil, now: Date())
            default:
                readout = EarReadout(sessionId: session.id, name: name, status: status, now: Date())
            }
            EarReadoutController.shared.offer(readout)
        }
    }

    /// Focus ended with finishes held: one chime, no session to name.
    static func focusReleased(sessionKey: ProviderSessionKey) {
        if AttentionPolicy.decide(.focusReleased, context(for: nil)).sound {
            SoundService.shared.playNotificationSound(sessionKey: sessionKey)
        }
    }
}
