import Foundation
import Observation

/// What an open question card and voice tell each other. It lives here so that drawing a card never builds the
/// voice store.
@MainActor
@Observable
final class CardVoice {
    /// The card on screen. An expired one carries the expired request's id, a read-only one none.
    nonisolated struct Card: Equatable, Sendable {
        let sessionKey: ProviderSessionKey
        let requestId: String?
    }

    /// The spoken answer as a card draws it.
    nonisolated struct Answer: Equatable, Sendable {
        nonisolated enum Phase: Equatable, Sendable {
            case listening(level: Float)
            /// Let go: the last words are coming, or the answer is being handed over.
            case writing
            case counting(from: Date, until: Date)
            case waitingForReturn
        }

        let requestId: String
        let words: String
        let phase: Phase
    }

    static let shared = CardVoice()

    /// Voice typing and Talk to agents are both on.
    static var isOn: Bool {
        guard #available(macOS 26, *) else { return false }
        return ExtensionID.voice.isOn(in: .standard) && UserDefaults.standard.bool(forKey: VoiceStore.talkKey)
    }

    private var cards: [Card] = []
    var answer: Answer?
    @ObservationIgnored var onCardsChange: () -> Void = {}

    var openCard: Card? { cards.last }

    func appeared(_ card: Card) {
        cards.append(card)
        onCardsChange()
    }

    /// Takes away one of its own only: a new card can appear before the one it replaces is gone.
    func disappeared(_ card: Card) {
        guard let index = cards.lastIndex(of: card) else { return }
        cards.remove(at: index)
        onCardsChange()
    }
}
