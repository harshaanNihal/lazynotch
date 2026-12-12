import Foundation

/// A moment the user may need to hear about. A2 only names them; A4 adds `AttentionPolicy.decide`.
enum AttentionMoment: Equatable {
    case needsYou(ask: String?)                // entered .waiting
    case finished(failed: Bool, wasBusy: Bool) // .turnEnded
    case reminder(minutes: Int)                // still waiting after the reminder delay
    case focusReleased                         // Focus ended with finishes held
}
