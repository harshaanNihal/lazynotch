import Observation
import SwiftUI

nonisolated struct HeldFinish: Equatable, Sendable, Identifiable {
    let sessionKey: ProviderSessionKey
    let name: String
    let finishedAt: Date
    /// How far into the run it finished; unlike `finishedAt`, a pause does not shift it along the bar.
    var elapsed: TimeInterval = 0
    var id: String { sessionKey.stableId }

    /// Where this finish sits on the Focus bar, 0...1.
    func barFraction(runDuration: TimeInterval) -> Double {
        runDuration > 0 ? min(max(elapsed / runDuration, 0), 1) : 0
    }
}

/// Holds "agent finished" sounds while a Focus run is going, then releases them as one sound and a summary.
@MainActor
@Observable
final class QuietFocus {
    static let shared = QuietFocus()

    private(set) var held: [HeldFinish] = []
    /// What was held when Focus ended; stays until acknowledged.
    private(set) var summary: [HeldFinish] = []

    @ObservationIgnored private var isObserving = false
    @ObservationIgnored private let timer: FocusTimer

    init(timer: FocusTimer = .shared) {
        self.timer = timer
    }

    nonisolated static func shouldHold(phase: FocusPhase, settingOn: Bool) -> Bool {
        guard settingOn, case .running(.focus, _) = phase else { return false }
        return true
    }

    /// A paused Focus run is still Focus; only completing, cancelling or resetting it releases what was held.
    nonisolated static func shouldRelease(phase: FocusPhase) -> Bool {
        switch phase {
        case .running(.focus, _), .paused(.focus, _): false
        default: true
        }
    }

    /// Returns true when the finish was held, so the caller skips its sound.
    func holdIfFocusing(sessionKey: ProviderSessionKey, name: String, settingOn: Bool = AppSettings.holdSoundsDuringFocus) -> Bool {
        guard Self.shouldHold(phase: timer.phase, settingOn: settingOn) else { return false }
        observePhase()
        summary = []
        held.removeAll { $0.sessionKey == sessionKey }
        let now = Date()
        held.append(HeldFinish(
            sessionKey: sessionKey, name: name, finishedAt: now,
            elapsed: timer.currentDuration - timer.remaining(at: now)
        ))
        return true
    }

    /// Moves everything held into the summary; true if anything was held.
    func release() -> Bool {
        guard !held.isEmpty else { return false }
        summary = held
        held = []
        return true
    }

    func acknowledge() {
        summary = []
    }

    func clear(sessionId: String) {
        held.removeAll { $0.id == sessionId }
        summary.removeAll { $0.id == sessionId }
    }

    #if DEBUG
    func seedDebugSample(_ items: [HeldFinish]) {
        held = items
        summary = []
    }
    #endif

    private func observePhase() {
        guard !isObserving else { return }
        isObserving = true
        track()
    }

    private func track() {
        withObservationTracking {
            _ = timer.phase
        } onChange: { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                if Self.shouldRelease(phase: self.timer.phase), let last = self.held.last, self.release() {
                    SoundService.shared.playNotificationSound(sessionKey: last.sessionKey, isInteractive: true)
                }
                self.track()
            }
        }
    }
}

/// Fleet pill under the flock strip: overlapping faces and a count while Focus holds finishes, a summary after.
struct QuietFocusPill: View {
    var quiet = QuietFocus.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var items: [HeldFinish] { quiet.held.isEmpty ? quiet.summary : quiet.held }
    private var isSummary: Bool { quiet.held.isEmpty }

    var body: some View {
        let palette = ThemeStore.shared.resolved.palette
        let size: CGFloat = 13
        Button(action: { quiet.acknowledge() }) {
            HStack(spacing: 6) {
                if !isSummary {
                    Text("Focus ·").panelFont(size: 11, weight: .medium)
                }
                HStack(spacing: -size * 0.4) {
                    ForEach(Array(items.suffix(3).enumerated()), id: \.element.id) { index, item in
                        GlowPet(mood: .idle, size: size, label: item.name)
                            .zIndex(Double(index))
                    }
                }
                .padding(.leading, size * 0.2)
                Text(isSummary ? String(localized: "\(items.count) finished while you focused") : String(localized: "\(items.count) finished"))
                    .panelFont(size: 11, weight: .medium) { $0.monospacedDigit() }
            }
            .foregroundColor(palette.inkSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: themedRadius(14), style: .continuous).fill(palette.well))
            .contentShape(RoundedRectangle(cornerRadius: themedRadius(14), style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
        .allowsHitTesting(isSummary)
        .accessibilityLabel(isSummary ? String(localized: "\(items.count) agents finished while you focused. Dismiss.") : String(localized: "\(items.count) agents finished during Focus"))
        .accessibilityRemoveTraits(isSummary ? [] : .isButton)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: items.count)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: isSummary)
    }
}
