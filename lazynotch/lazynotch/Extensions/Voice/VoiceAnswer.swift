import Foundation

/// The question a spoken answer is for, frozen when the hold starts.
nonisolated struct VoiceQuestion: Equatable, Sendable {
    let key: ProviderSessionKey
    /// The card that was there at key-down. A different one at submit means nothing is sent.
    let requestId: String
    let name: String
    let question: String
    /// The card's choices, without the free-text one. Voice never picks them.
    let options: [String]
}

nonisolated enum VoiceQuestionChoice: Equatable, Sendable {
    case question(VoiceQuestion)
    /// A question is there but voice cannot answer it; why, as shown to the user.
    case refused(String)
    /// Nothing is asking: the words are a message, as without this feature.
    case none
}

/// Which question a hold of right Command answers.
@MainActor
struct VoiceQuestions {
    var all: [SessionData]
    /// The agents the panel lists; one folded under another cannot be opened.
    var fleet: [SessionData]
    var openCard: CardVoice.Card?
    var isPanelOpen: Bool
    var name: (SessionData) -> String

    static var live: Self {
        let store = SessionStore.shared
        return Self(
            all: store.sortedSessions,
            fleet: store.fleetSessions,
            openCard: CardVoice.shared.openCard,
            isPanelOpen: NotchPanelManager.shared.isExpanded,
            name: { store.displaySessionLabel(for: $0) }
        )
    }

    /// The card open in the panel; with the panel closed, the only agent asking. A panel showing something else
    /// has no card on screen, so nothing can be answered unseen.
    func choose() -> VoiceQuestionChoice {
        if isPanelOpen { return openCard.map(check) ?? .none }
        let asking = fleet.filter {
            !$0.pendingQuestions.isEmpty && $0.pendingQuestionResponseContext?.kind == .askUserQuestion
        }
        guard let first = asking.first else { return .none }
        guard asking.count == 1 else {
            return .refused(String(localized: "Several agents are asking. Open the one you mean."))
        }
        return check(CardVoice.Card(sessionKey: first.sessionKey, requestId: first.pendingQuestionResponseContext?.requestId))
    }

    func check(_ card: CardVoice.Card) -> VoiceQuestionChoice {
        guard let requestId = card.requestId else {
            return .refused(String(localized: "Answer this one in the terminal"))
        }
        guard let session = all.first(where: { $0.sessionKey == card.sessionKey }),
              let context = session.pendingQuestionResponseContext, context.requestId == requestId,
              let question = session.pendingQuestions.first else {
            return .refused(String(localized: "That question isn't waiting anymore"))
        }
        guard context.kind == .askUserQuestion else {
            return .refused(String(localized: "Answer this one with a click"))
        }
        guard session.pendingQuestions.count == 1 else {
            return .refused(String(localized: "Several questions here. Answer them with a click."))
        }
        guard question.takesOwnAnswer else {
            return .refused(String(localized: "This card doesn't take your own answer"))
        }
        return .question(VoiceQuestion(
            key: session.sessionKey, requestId: requestId, name: name(session), question: question.question,
            options: question.options.map(\.label).filter { !PendingQuestion.isFreeTextOptionLabel($0) }
        ))
    }

    /// Whether the card captured at key-down is still the one waiting.
    func isStillAsked(_ question: VoiceQuestion) -> Bool {
        if case .question = check(CardVoice.Card(sessionKey: question.key, requestId: question.requestId)) { true } else { false }
    }

    /// What the question's card draws for this state; nil when it draws nothing.
    static func cardAnswer(_ question: VoiceQuestion?, _ state: VoiceState) -> CardVoice.Answer? {
        guard let question else { return nil }
        let words: String
        let phase: CardVoice.Answer.Phase
        switch state {
        case .starting: (words, phase) = ("", .listening(level: 0))
        case .listening(let text, let level, _): (words, phase) = (text, .listening(level: level))
        case .finishing(let text), .delivering(let text): (words, phase) = (text, .writing)
        case .sending(let text, let until):
            words = text
            phase = until.map { .counting(from: $0.addingTimeInterval(-(VoiceStore.countdown / .seconds(1))), until: $0) }
                ?? .waitingForReturn
        case .idle, .done, .message, .sent: return nil
        }
        return CardVoice.Answer(requestId: question.requestId, words: words, phase: phase)
    }
}
