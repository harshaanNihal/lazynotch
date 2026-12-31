import AppKit
import SwiftUI

struct QuestionPromptView: View {
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage

    let questions: [PendingQuestion]
    let provider: AgentProvider
    let responseHint: String?
    let permissionRisk: (risk: PermissionRisk, reason: String)?
    /// Shown under the "Don't ask again" option: how often this rule was allowed from the notch.
    let rememberHint: String?
    /// The request and namespace the chosen option morphs into its feed row through; nil without full motion.
    let answerLanding: (requestId: String, namespace: Namespace.ID)?
    let onSubmitAnswers: (([Int: Int], [Int: String]) -> Bool)?
    /// The agent asked for a tool permission, not an ordinary question. Only answerable in place.
    private let isPermissionRequest: Bool
    /// The hook stopped waiting, so the card is for reading: it says to answer in the terminal and offers no answers.
    private let isExpired: Bool
    let onAnswerInAgent: (() -> Void)?
    /// Jumps to the agent's terminal (⌘J); shown on permission requests so the context can be inspected.
    let onOpenTerminal: (() -> Void)?
    /// Denies the permission request with a reason for the agent: the deny option's index, then the typed text.
    let onDenyWithReason: ((Int, String) -> Bool)?
    /// How voice knows this card is on screen.
    let voiceCard: CardVoice.Card?
    @State private var isEnteringDenyReason = false
    @State private var denyReason = ""
    @State private var allowHintShakePhase: CGFloat = 0
    @State private var submitFailed = false
    @State private var currentIndex = 0
    @State private var answers = QuestionAnswers()
    @State private var editingFreeTextQuestionIndex: Int?
    @State private var pressedOptionIndex: Int?
    @State private var isSubmitting = false
    @State private var focusedFreeTextQuestionIndex: Int?
    @State private var responseHintShakePhase: CGFloat = 0
    /// Hold to allow: the row being held, and how far its amber sweep has filled.
    @State private var holdingIndex: Int?
    @State private var holdProgress: CGFloat = 0
    @State private var holdTask: Task<Void, Never>?
    @State private var holdStartedAt: Date?
    @State private var didAbortHold = false
    /// Two-step confirm: the row whose first click is waiting for a second.
    @State private var armedIndex: Int?
    @State private var armTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    private var motionOff: Bool { reduceMotion || ThemeStore.shared.resolved.motion == .still }
    private var pressAnimation: Animation? { Motion.press(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion) }

    init(
        questions: [PendingQuestion],
        provider: AgentProvider = .claude,
        responseHint: String? = nil,
        permissionRisk: (risk: PermissionRisk, reason: String)? = nil,
        rememberHint: String? = nil,
        isPermissionRequest: Bool = false,
        isExpired: Bool = false,
        answerLanding: (requestId: String, namespace: Namespace.ID)? = nil,
        onSubmitAnswers: (([Int: Int], [Int: String]) -> Bool)? = nil,
        onAnswerInAgent: (() -> Void)? = nil,
        onOpenTerminal: (() -> Void)? = nil,
        onDenyWithReason: ((Int, String) -> Bool)? = nil,
        voiceCard: CardVoice.Card? = nil
    ) {
        self.questions = questions
        self.provider = provider
        self.responseHint = responseHint
        self.permissionRisk = permissionRisk
        self.rememberHint = rememberHint
        self.answerLanding = answerLanding
        self.onSubmitAnswers = onSubmitAnswers
        self.isPermissionRequest = isPermissionRequest && onSubmitAnswers != nil
        self.isExpired = isExpired
        self.onAnswerInAgent = onAnswerInAgent
        self.onOpenTerminal = onOpenTerminal
        self.onDenyWithReason = onDenyWithReason
        self.voiceCard = voiceCard
    }

    private var clampedIndex: Int {
        min(currentIndex, questions.count - 1)
    }

    private var current: PendingQuestion {
        questions[clampedIndex]
    }

    /// A card's own fill is the well, so boxes on it need another.
    private var boxFill: Color { cardPage == nil ? NightPalette.well : cardLift }

    private var hasMultipleQuestions: Bool {
        questions.count > 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // First, so a card taller than its space still opens on it.
            if isExpired {
                expiredNotice
                    .padding(.bottom, 10 * panelScale)
            }
            if onSubmitAnswers == nil, hasMultipleQuestions {
                // Nothing to step through when the card only reads, so every question shows at once.
                VStack(alignment: .leading, spacing: 16 * panelScale) {
                    ForEach(questions.indices, id: \.self) { questionBlock(at: $0) }
                }
            } else {
                questionBlock(at: clampedIndex)
            }
            if showsKeyHints {
                keyHints
                    .padding(.top, 6 * panelScale)
            }
            if let responseHint {
                Text(responseHint)
                    .panelFont(size: 10, weight: .medium) { $0.italic() }
                    .foregroundColor(TerminalColors.secondaryText)
                    .padding(.top, 6 * panelScale)
                    .modifier(QuestionHintShake(animatableData: responseHintShakePhase))
                if let onAnswerInAgent {
                    Button(action: onAnswerInAgent) {
                        Text("Answer in \(provider.displayName)")
                            .panelFont(size: 11, weight: .semibold)
                            .foregroundColor(accentColor)
                            .padding(.vertical, 4 * panelScale)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .padding(.top, 4 * panelScale)
                }
            }
            if submitFailed, !isExpired {
                Text("Couldn't send. Answer in the terminal (⌘J).")
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .padding(.top, 6 * panelScale)
                    .modifier(QuestionHintShake(animatableData: responseHintShakePhase))
            }
        }
        .padding(.leading, cardPage == nil ? 12 * panelScale : 0)
        .padding(.vertical, 2 * panelScale)
        .frame(maxWidth: .infinity, alignment: .leading)
        // The needs-you rule frames the request in place of a card.
        .overlay(alignment: .leading) {
            if cardPage == nil {
                Rectangle().fill(accentColor).frame(width: 2)
            }
        }
        .padding(.vertical, 8 * panelScale)
        .onChange(of: questions.map(\.question)) {
            resetAnswerState()
        }
        .onChange(of: pressedOptionIndex) { _, index in
            if let index, !confirmsTwice, current.options.indices.contains(index), isGuardedAllow(current.decision(at: index)) {
                beginHold(index)
            } else if holdingIndex != nil {
                endHold()
            }
        }
        .onAppear { if let voiceCard { CardVoice.shared.appeared(voiceCard) } }
        .onDisappear {
            endHold()
            disarm()
            if let voiceCard { CardVoice.shared.disappeared(voiceCard) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .lazyNotchQuestionOptionShortcut)) { notification in
            guard let optionNumber = notification.object as? Int,
                  Self.answersNumberKeys(isPermissionRequest: isPermissionRequest) else { return }
            // The panel posts every key repeat; a key still held after its card answered must not answer the next one.
            let event = NSApp.currentEvent
            if let event, event.type == .keyDown, event.isARepeat { return }
            selectOption(index: optionNumber - 1)
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckApprovePermission)) { _ in
            guard isPermissionRequest,
                  let index = current.optionIndex(for: .allowOnce) else {
                return
            }
            if permissionRisk?.risk == .danger {
                // ⌘↩ never allows a danger request in one press: shake the hint and arm the second press.
                withAnimation(motionOff ? nil : .easeInOut(duration: 0.28)) { allowHintShakePhase += 1 }
                confirmTwice(index)
                return
            }
            selectOption(index: index)
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckDenyPermission)) { _ in
            guard isPermissionRequest,
                  let index = current.optionIndex(for: .deny) else {
                return
            }
            if isEnteringDenyReason { submitDenyReason(denyReason); return }
            selectOption(index: index)
        }
    }

    /// Bare digits answer multi-option questions, where the numbers show. A permission request shows none, so a stray digit must not allow it.
    static func answersNumberKeys(isPermissionRequest: Bool) -> Bool { !isPermissionRequest }

    /// Real permission requests only; a danger request keeps just its "Hold to allow".
    private var showsKeyHints: Bool {
        isPermissionRequest && permissionRisk?.risk != .danger && AppSettings.showKeysOnRequestCards()
            && !SessionStore.approvableSafePermissionSessions(from: SessionStore.shared.sortedSessions).isEmpty
    }

    private var keyHints: some View {
        // ⌘↩ and ⌘⌫ sit on the Yes and No rows and ⌘J on the Open terminal action, so this line names only the bulk key.
        let hints: [(keys: String, label: String)] = [("⇧⌘↩", String(localized: "all read-only"))]
        return HStack(spacing: 6 * panelScale) {
            ForEach(Array(hints.enumerated()), id: \.offset) { index, hint in
                if index > 0 {
                    Text(verbatim: "·").foregroundColor(TerminalColors.dimmedText)
                }
                KeyCap(text: hint.keys)
                Text(verbatim: hint.label)
            }
        }
        .panelFont(size: 10, weight: .medium)
        .foregroundColor(TerminalColors.secondaryText)
        .lineLimit(1)
        .accessibilityHidden(true)
    }

    private var expiredNotice: some View {
        VStack(alignment: .leading, spacing: 6 * panelScale) {
            Text("This can't be answered here anymore. Answer in the terminal.")
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.primaryText)
                .fixedSize(horizontal: false, vertical: true)
                .modifier(QuestionHintShake(animatableData: responseHintShakePhase))
            if let onOpenTerminal {
                PanelTextAction(title: "Open terminal", role: .needsYou, size: .small, trailing: { KeyCap(text: "⌘J") }, action: onOpenTerminal)
            }
        }
    }

    private func questionBlock(at index: Int) -> some View {
        let question = questions[index]
        return VStack(alignment: .leading, spacing: 0) {
            questionHeader(question, at: index)
                .padding(.bottom, 4 * panelScale)
            questionText(question)
                .padding(.bottom, 6 * panelScale)
            if let plan = question.planPreview {
                planPreview(plan)
                    .padding(.bottom, 6 * panelScale)
            }
            if let diff = question.diffPreview {
                diffPeek(diff)
                    .padding(.bottom, 6 * panelScale)
            }
            if onSubmitAnswers != nil {
                optionsList
            } else if question.decisions == nil || (!isExpired && provider == .codex) {
                // A bare Yes and No that can't be pressed would only look like buttons.
                readOnlyOptions(question)
            }
        }
    }

    private func questionHeader(_ question: PendingQuestion, at index: Int) -> some View {
        HStack(spacing: 6 * panelScale) {
            if let header = question.header {
                Text(header)
                    .panelKicker(isNeedsYou: true)
            }

            if hasMultipleQuestions {
                Text("(\(index + 1)/\(questions.count))")
                    .panelFont(size: 10, weight: .medium) { $0.monospacedDigit() }
                    .foregroundColor(TerminalColors.secondaryText)
            }

            Spacer()

            riskLabelView

            if hasMultipleQuestions, onSubmitAnswers != nil {
                paginationControls
            }
        }
    }

    /// Plain text on the right of the kicker: fault red for danger, lime for read-only. No chip.
    @ViewBuilder
    private var riskLabelView: some View {
        if let permissionRisk {
            switch permissionRisk.risk {
            case .safe:
                riskLabel(text: String(localized: "Read-only"), color: NightPalette.glowInk)
            case .danger:
                riskLabel(text: permissionRisk.reason, color: TerminalColors.red)
            case .review:
                EmptyView()
            }
        }
    }

    private func riskLabel(text: String, color: Color) -> some View {
        Text(text)
            .panelFont(size: 10, weight: .semibold)
            .foregroundColor(color)
            .lineLimit(2)
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(text)
    }

    private var paginationControls: some View {
        HStack(spacing: 2 * panelScale) {
            Button(action: { showQuestion(at: currentIndex - 1) }) {
                Image(systemName: "chevron.left")
                    .panelIcon(size: 9, weight: .semibold)
                    .foregroundColor(currentIndex > 0 ? TerminalColors.primaryText : TerminalColors.dimmedText)
                    .frame(width: 24 * panelScale, height: 24 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(String(localized: "Previous question"))
            .disabled(isSubmitting || currentIndex == 0)

            Button(action: { showQuestion(at: currentIndex + 1) }) {
                Image(systemName: "chevron.right")
                    .panelIcon(size: 9, weight: .semibold)
                    .foregroundColor(currentIndex < questions.count - 1 ? TerminalColors.primaryText : TerminalColors.dimmedText)
                    .frame(width: 24 * panelScale, height: 24 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(String(localized: "Next question"))
            .disabled(isSubmitting || currentIndex == questions.count - 1)
        }
    }

    private func planPreview(_ markdown: String) -> some View {
        let text = (try? AttributedString(
            markdown: markdown,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        )) ?? AttributedString(markdown)
        return ScrollView {
            Text(text)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.primaryText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6 * panelScale)
        }
        .frame(maxHeight: 110 * panelScale)
        .background(boxFill)
        .clipShape(RoundedRectangle(cornerRadius: themedRadius(6)))
    }

    private func diffPeek(_ lines: [DiffPeek.Line]) -> some View {
        VStack(alignment: .leading, spacing: 2 * panelScale) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                let removed = line.kind == .removed
                Text((removed ? "\u{2212} " : "+ ") + line.text)
                    .panelFont(size: 10, design: .monospaced)
                    .foregroundColor(removed ? TerminalColors.dimmedText : TerminalColors.green)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .accessibilityLabel(removed
                        ? String(localized: "Removed: \(line.text)")
                        : String(localized: "Added: \(line.text)"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(6 * panelScale)
        // Added lines in green are 4.26:1 on Daylight's well; its ground holds 4.9:1.
        .background(cardPage != nil || ThemeStore.shared.resolved.colorScheme == .light ? ThemeStore.shared.resolved.palette.ground : boxFill)
        .clipShape(RoundedRectangle(cornerRadius: themedRadius(6)))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func questionText(_ question: PendingQuestion) -> some View {
        let text = Text(SetupState.abbreviatingHomeInText(question.question))
            .modifier(QuestionTextRole(isCommand: isPermissionRequest))
            .foregroundColor(TerminalColors.primaryText)
            .fixedSize(horizontal: false, vertical: true)
        if isPermissionRequest && question.question.count > 180 {
            ScrollView {
                text.frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 96 * panelScale)
        } else {
            text
        }
    }

    private var optionsList: some View {
        VStack(alignment: .leading, spacing: (cardPage == nil ? 8 : 6) * panelScale) {
            optionsLayout {
                ForEach(Array(current.options.enumerated()), id: \.offset) { index, option in
                    let isFreeTextOption = PendingQuestion.isFreeTextOptionLabel(option.label)

                    if !isFreeTextOption {
                        let isGuarded = isGuardedAllow(current.decision(at: index))
                        Button {
                            let aborted = didAbortHold
                            didAbortHold = false
                            // A held row answers when its sweep fills; keyboard activation or a quick tap falls back to two-step confirm.
                            if !isGuarded {
                                selectOption(index: index)
                            } else if confirmsTwice || !aborted {
                                confirmTwice(index)
                            }
                        } label: {
                            highlightedOptionRow(
                                index: index,
                                option: option,
                                isSelected: answers.selectedOption(for: clampedIndex) == index,
                                isPressed: pressedOptionIndex == index
                            )
                            .modifier(MatchedLanding(
                                id: hasMultipleQuestions ? nil : answerLanding.map { SessionAnswer.landingId(requestId: $0.requestId, optionIndex: index) },
                                namespace: answerLanding?.namespace
                            ))
                        }
                        .buttonStyle(PressableButtonStyle())
                        .disabled(isSubmitting)
                        .simultaneousGesture(pressGesture(for: index))
                        .accessibilityHint(isGuarded ? String(localized: "Needs a second click to allow") : "")
                        .accessibilityAddTraits(answers.selectedOption(for: clampedIndex) == index ? .isSelected : [])
                        // Voice Control and Switch Control can't hold, so their press takes the two-step path.
                        .accessibilityAction {
                            if isGuarded { confirmTwice(index) } else { selectOption(index: index) }
                        }
                    } else {
                        if let voiceAnswer {
                            voiceRow(voiceAnswer)
                        } else if editingFreeTextQuestionIndex == clampedIndex {
                            freeTextInputRow(index: index, option: option)
                        } else {
                            Button {
                                beginFreeTextEntry()
                            } label: {
                                highlightedOptionRow(
                                    index: index,
                                    option: (
                                        label: option.label,
                                        description: freeTextDescription(for: clampedIndex)
                                    ),
                                    isSelected: answers.custom(for: clampedIndex)?.isEmpty == false,
                                    isPressed: pressedOptionIndex == index
                                )
                            }
                            .buttonStyle(PressableButtonStyle())
                            .simultaneousGesture(pressGesture(for: index))
                        }
                    }
                }
                if isPermissionRequest, let onOpenTerminal {
                    PanelTextAction(title: "Open terminal", role: .quiet, size: .small, trailing: { KeyCap(text: "⌘J") }, action: onOpenTerminal)
                }
            }
            if let voiceAnswer {
                voiceHint(voiceAnswer.phase)
            } else if offersVoice {
                HStack(spacing: 6 * panelScale) {
                    KeyCap(text: "right ⌘")
                    Text("hold to speak")
                }
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)
            }
            // Its own line, under the answers: beside Yes, No and Open terminal it doesn't fit the card.
            if isPermissionRequest, onDenyWithReason != nil {
                if isEnteringDenyReason {
                    denyReasonRow
                } else {
                    PanelTextAction(title: "Deny with reason", role: .quiet, size: .small, action: beginDenyReason)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// What is being said to this card, and no other.
    private var voiceAnswer: CardVoice.Answer? {
        guard !isPermissionRequest, let answer = CardVoice.shared.answer, answer.requestId == voiceCard?.requestId else {
            return nil
        }
        return answer
    }

    private var offersVoice: Bool {
        voiceCard?.requestId != nil && onSubmitAnswers != nil && !isPermissionRequest && !isExpired
            && questions.count == 1 && current.takesOwnAnswer && CardVoice.isOn
    }

    /// The free-text row, filled by voice. The theme's accent, never amber: nothing here needs you more than before.
    private func voiceRow(_ answer: CardVoice.Answer) -> some View {
        let accent = ThemeStore.shared.resolved.palette.aliveInk
        let level: Float? = if case .listening(let level) = answer.phase { level } else { nil }
        return HStack(spacing: 8 * panelScale) {
            if let level {
                HStack(spacing: 2 * panelScale) {
                    ForEach(Array([0.6, 1, 0.75].enumerated()), id: \.offset) { _, weight in
                        Capsule()
                            .fill(accent)
                            .frame(width: 2 * panelScale, height: (3 + 9 * CGFloat(min(max(level, 0), 1)) * weight) * panelScale)
                    }
                }
                .frame(height: 12 * panelScale)
                .animation(motionOff ? nil : .easeOut(duration: 0.1), value: level)
            }
            Group {
                if answer.words.isEmpty {
                    Text("Listening…").foregroundColor(TerminalColors.secondaryText)
                } else {
                    Text(verbatim: answer.words).foregroundColor(TerminalColors.primaryText)
                }
            }
            .panelFont(size: 11, weight: .medium)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 8 * panelScale)
        .padding(.vertical, 6 * panelScale)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(accent.opacity(0.14))
        .overlay(alignment: .bottomLeading) {
            if case .counting(let from, let until) = answer.phase {
                TimelineView(.animation(paused: motionOff)) { context in
                    let left = until.timeIntervalSince(context.date) / max(until.timeIntervalSince(from), 0.001)
                    Rectangle()
                        .fill(accent)
                        .frame(height: 2)
                        .scaleEffect(x: motionOff ? 1 : min(1, max(0, left)), anchor: .leading)
                }
                .accessibilityHidden(true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func voiceHint(_ phase: CardVoice.Answer.Phase) -> some View {
        HStack(spacing: 6 * panelScale) {
            switch phase {
            case .listening:
                KeyCap(text: "right ⌘")
                Text("listening")
            case .writing:
                EmptyView()
            case .counting(let from, let until):
                TimelineView(.periodic(from: from, by: 0.1)) { context in
                    Text("Sending in \(max(1, Int(until.timeIntervalSince(context.date).rounded(.up))))")
                }
                .fixedSize()
                KeyCap(text: "esc")
                Text("Stop")
            case .waitingForReturn:
                KeyCap(text: "Return")
                Text("Send")
                KeyCap(text: "esc")
                Text("Stop")
            }
        }
        .panelFont(size: 10, weight: .medium) { $0.monospacedDigit() }
        .foregroundColor(TerminalColors.secondaryText)
    }

    /// A two-choice permission request sits side by side; multi-option requests or requests with descriptions stack so nothing clips.
    static func usesHorizontalOptionsLayout(
        isPermissionRequest: Bool,
        options: [(label: String, description: String?)]
    ) -> Bool {
        isPermissionRequest && options.count <= 2 && options.allSatisfy { $0.description == nil }
    }

    private func optionsLayout<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        Group {
            if Self.usesHorizontalOptionsLayout(isPermissionRequest: isPermissionRequest, options: current.options) {
                // Yes, No and Open terminal don't fit one line in every language; stack them rather than let the row
                // widen the card past the panel.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: cardPage == nil ? .firstTextBaseline : .center, spacing: (cardPage == nil ? 24 : 8) * panelScale) { content() }
                    VStack(alignment: .leading, spacing: (cardPage == nil ? 8 : 6) * panelScale) { content() }
                }
            } else {
                VStack(alignment: .leading, spacing: (cardPage == nil ? 8 : 6) * panelScale) { content() }
            }
        }
        .padding(.top, 8 * panelScale)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func freeTextInputRow(
        index: Int,
        option: (label: String, description: String?)
    ) -> some View {
        let questionIndex = clampedIndex
        let answer = answers.custom(for: questionIndex) ?? ""
        let isSelected = !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return HStack(alignment: .center, spacing: 8 * panelScale) {
            VStack(alignment: .leading, spacing: 2 * panelScale) {
                Text(option.label)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.primaryText)

                InlineAnswerTextField(text: Binding(
                    get: { answers.custom(for: questionIndex) ?? "" },
                    set: { answers.setCustom($0, for: questionIndex) }
                ), isFocused: focusedFreeTextQuestionIndex == questionIndex, panelScale: panelScale) { submittedText in
                    submitFreeTextAnswer(submittedText, for: questionIndex)
                }
                .frame(height: 14 * PanelTypography.fontScale(panelScale: panelScale))
            }

            Spacer(minLength: 8 * panelScale)

            Button {
                submitFreeTextAnswer(answer, for: questionIndex)
            } label: {
                Image(systemName: "arrow.turn.down.left")
                    .panelIcon(size: 9, weight: .semibold)
                    .foregroundColor(isSelected ? TerminalColors.primaryText : TerminalColors.dimmedText)
                    .frame(width: 24 * panelScale, height: 24 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(String(localized: "Submit answer"))
            .disabled(!isSelected || isSubmitting)
        }
        .padding(.horizontal, 8 * panelScale)
        .padding(.vertical, 6 * panelScale)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(boxFill)
        .clipShape(RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous))
        .onAppear {
            focusedFreeTextQuestionIndex = questionIndex
        }
    }

    private var denyReasonRow: some View {
        HStack(alignment: .center, spacing: 8 * panelScale) {
            InlineAnswerTextField(
                text: $denyReason,
                isFocused: isEnteringDenyReason,
                panelScale: panelScale,
                placeholder: String(localized: "Reason for the agent"),
                onCancel: cancelDenyReason,
                onSubmit: submitDenyReason
            )
            .frame(height: 14 * PanelTypography.fontScale(panelScale: panelScale))

            Button { submitDenyReason(denyReason) } label: {
                Image(systemName: "arrow.turn.down.left")
                    .panelIcon(size: 9, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .frame(width: 24 * panelScale, height: 24 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel(String(localized: "Deny with reason"))
            .disabled(isSubmitting)
        }
        .padding(.horizontal, 8 * panelScale)
        .padding(.vertical, 6 * panelScale)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(boxFill)
        .clipShape(RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous))
    }

    private func beginDenyReason() {
        guard !isSubmitting else { return }
        isEnteringDenyReason = true
    }

    private func cancelDenyReason() {
        isEnteringDenyReason = false
        denyReason = ""
    }

    /// Return sends the deny with whatever was typed; an empty field is a plain deny.
    private func submitDenyReason(_ reason: String) {
        guard !isSubmitting, let onDenyWithReason, let index = current.optionIndex(for: .deny) else { return }
        submitFailed = false
        isSubmitting = true
        if onDenyWithReason(index, reason) {
            HapticService.shared.playNavigationTap()
        } else {
            isSubmitting = false
            reportSubmitFailure()
        }
    }

    private func highlightedOptionRow(
        index: Int,
        option: (label: String, description: String?),
        isSelected: Bool = false,
        isPressed: Bool = false
    ) -> some View {
        QuestionActionRow(
            number: isPermissionRequest ? nil : index + 1,
            // Display only: answers follow the option's decision, not its label.
            title: armedIndex == index ? String(localized: "Press again to allow") : option.label,
            description: description(at: index, option),
            hint: actionHint(for: current.decision(at: index)),
            role: current.decision(at: index) == .allowOnce ? .needsYou : .normal,
            holdProgress: holdingIndex == index ? holdProgress : nil,
            hintShake: current.decision(at: index) == .allowOnce ? allowHintShakePhase : 0
        )
    }

    /// Danger never promises ⌘↩, which needs a second press there: hold, or two clicks when motion is off.
    static func allowHint(risk: PermissionRisk?, confirmsTwice: Bool) -> String {
        guard risk == .danger else { return "⌘↩" }
        return confirmsTwice ? String(localized: "Needs a second click to allow") : String(localized: "Hold to allow")
    }

    /// Yes: its allow hint. No: "⌘⌫".
    private func actionHint(for decision: PermissionRequestDecision?) -> String? {
        guard isPermissionRequest else { return nil }
        if decision == .allowOnce {
            return Self.allowHint(risk: permissionRisk?.risk, confirmsTwice: confirmsTwice)
        }
        if decision == .deny { return "⌘⌫" }
        if isGuardedAllow(decision), !confirmsTwice { return String(localized: "Hold to allow") }
        return nil
    }

    private func freeTextDescription(for questionIndex: Int) -> String {
        let answer = answers.custom(for: questionIndex)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return answer.isEmpty ? String(localized: "Type a custom answer") : answer
    }


    private static let pressDragTolerance: CGFloat = 8

    private func pressGesture(for index: Int) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let withinTolerance =
                    abs(value.translation.width) <= Self.pressDragTolerance &&
                    abs(value.translation.height) <= Self.pressDragTolerance

                if !isSubmitting && withinTolerance {
                    pressedOptionIndex = index
                } else if pressedOptionIndex == index {
                    pressedOptionIndex = nil
                }
            }
            .onEnded { _ in
                if let started = holdStartedAt, Date().timeIntervalSince(started) >= 0.18 {
                    didAbortHold = true
                }
                holdStartedAt = nil
                pressedOptionIndex = nil
            }
    }

    /// Reduce Motion, Still and VoiceOver get a second click in place of the sweep.
    private var confirmsTwice: Bool { motionOff || voiceOverEnabled }

    static let holdDuration: TimeInterval = 0.6

    /// A danger-rated permission's allow options need a deliberate act: a 0.6s hold, or two clicks.
    static func needsDeliberateAllow(decision: PermissionRequestDecision?, risk: PermissionRisk?) -> Bool {
        risk == .danger && (decision == .allowOnce || decision == .allowAndRemember)
    }

    private func isGuardedAllow(_ decision: PermissionRequestDecision?) -> Bool {
        isPermissionRequest && Self.needsDeliberateAllow(decision: decision, risk: permissionRisk?.risk)
    }

    private func beginHold(_ index: Int) {
        holdTask?.cancel()
        if holdingIndex != index { holdProgress = 0 }
        holdingIndex = index
        holdStartedAt = Date()
        didAbortHold = false
        let remaining = Self.holdDuration * (1 - holdProgress)
        withAnimation(.linear(duration: remaining)) { holdProgress = 1 }
        holdTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(remaining))
            // Fails closed: a missed release event must not turn a tap into an allow.
            guard !Task.isCancelled, pressedOptionIndex == index, isStillHeld else { return }
            holdTask = nil
            HapticService.shared.playToggle()
            selectOption(index: index)
        }
    }

    /// Reads the hardware, not the events, so a hold completes only while the button is really down.
    private var isStillHeld: Bool {
        NSEvent.pressedMouseButtons & 1 != 0
    }

    /// Drains whatever the sweep had filled; a completed hold has already answered.
    private func endHold() {
        holdTask?.cancel()
        holdTask = nil
        withAnimation(motionOff ? nil : .easeOut(duration: 0.25)) { holdProgress = 0 }
    }

    private func confirmTwice(_ index: Int) {
        guard !isSubmitting else { return }
        if armedIndex == index {
            disarm()
            selectOption(index: index)
            return
        }
        armedIndex = index
        AccessibilityNotification.Announcement(String(localized: "Press again to allow")).post()
        armTask?.cancel()
        armTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            armedIndex = nil
        }
    }

    private func disarm() {
        armTask?.cancel()
        armTask = nil
        armedIndex = nil
    }

    private func selectOption(index optionIndex: Int) {
        guard !isSubmitting,
              let onSubmitAnswers,
              current.options.indices.contains(optionIndex) else {
            if onSubmitAnswers == nil, current.options.indices.contains(optionIndex) {
                wiggleResponseHint()
            }
            return
        }

        if PendingQuestion.isFreeTextOptionLabel(current.options[optionIndex].label) {
            pressedOptionIndex = nil
            beginFreeTextEntry()
            return
        }

        submitFailed = false
        answers.select(option: optionIndex, for: clampedIndex)
        editingFreeTextQuestionIndex = nil
        focusedFreeTextQuestionIndex = nil
        _ = advanceOrSubmit(from: clampedIndex, onSubmitAnswers)
    }

    /// Moves to the next unanswered question, or submits once all are answered. False only when a submit was refused.
    private func advanceOrSubmit(from questionIndex: Int, _ onSubmitAnswers: ([Int: Int], [Int: String]) -> Bool) -> Bool {
        if !answers.allAnswered(count: questions.count) {
            HapticService.shared.playNavigationTap()
            if let nextIndex = answers.nextUnanswered(after: questionIndex, count: questions.count) {
                showQuestion(at: nextIndex)
            }
            return true
        }

        isSubmitting = true
        let didSubmit = onSubmitAnswers(answers.optionIndexes, answers.customAnswers)
        if didSubmit {
            HapticService.shared.playNavigationTap()
        } else {
            isSubmitting = false
            reportSubmitFailure()
        }
        return didSubmit
    }

    private func beginFreeTextEntry() {
        guard !isSubmitting, onSubmitAnswers != nil else { return }
        editingFreeTextQuestionIndex = clampedIndex
        answers.beginCustom(for: clampedIndex)
        focusedFreeTextQuestionIndex = clampedIndex
    }

    private func submitFreeTextAnswer(_ rawAnswer: String, for questionIndex: Int) {
        let answer = rawAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isSubmitting,
              let onSubmitAnswers,
              questionIndex == clampedIndex,
              !answer.isEmpty else {
            return
        }

        answers.setCustom(answer, for: questionIndex)
        editingFreeTextQuestionIndex = nil
        focusedFreeTextQuestionIndex = nil
        if !advanceOrSubmit(from: questionIndex, onSubmitAnswers) {
            editingFreeTextQuestionIndex = questionIndex
            focusedFreeTextQuestionIndex = questionIndex
        }
    }

    private func reportSubmitFailure() {
        submitFailed = true
        AccessibilityNotification.Announcement(String(localized: "Couldn't send. Answer in the terminal (⌘J).")).post()
        wiggleResponseHint()
    }

    private func wiggleResponseHint() {
        guard responseHint != nil || submitFailed || isExpired else { return }
        withAnimation(motionOff ? nil : .easeInOut(duration: 0.28)) {
            responseHintShakePhase += 1
        }
    }

    private func showQuestion(at index: Int) {
        disarm()
        currentIndex = min(max(0, index), questions.count - 1)
        pressedOptionIndex = nil
        focusedFreeTextQuestionIndex = editingFreeTextQuestionIndex == currentIndex ? currentIndex : nil
    }


    private func resetAnswerState() {
        currentIndex = 0
        answers = QuestionAnswers()
        editingFreeTextQuestionIndex = nil
        focusedFreeTextQuestionIndex = nil
        pressedOptionIndex = nil
        isSubmitting = false
        submitFailed = false
        cancelDenyReason()
        endHold()
        disarm()
        holdingIndex = nil
        holdStartedAt = nil
        didAbortHold = false
    }

    /// The option's own line; the remember option gets the history hint on a line of its own.
    private func description(at index: Int, _ option: (label: String, description: String?)) -> String? {
        guard let rememberHint, current.decision(at: index) == .allowAndRemember else { return option.description }
        return [option.description, rememberHint].compactMap { $0 }.joined(separator: "\n")
    }

    /// The options as text. "Type something" is left out: it only means something where you can type.
    private func readOnlyOptions(_ question: PendingQuestion) -> some View {
        VStack(alignment: .leading, spacing: (cardPage == nil ? 8 : 6) * panelScale) {
            ForEach(Array(question.options.enumerated()), id: \.offset) { index, option in
                if !PendingQuestion.isFreeTextOptionLabel(option.label) {
                    // A remembered permission rule can be a whole command, so only a question's text runs free.
                    optionRow(index: index, option: option, descriptionLines: question.decisions == nil ? nil : 3)
                        .modifier(ReadOnlyOptionFill(isOn: cardPage != nil))
                        .onTapGesture { wiggleResponseHint() }
                }
            }
        }
        .padding(.top, 8 * panelScale)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func optionRow(
        index: Int,
        option: (label: String, description: String?),
        descriptionLines: Int?
    ) -> some View {
        HStack(alignment: .top, spacing: 6 * panelScale) {
            Text("\(index + 1).")
                .panelFont(size: 11, weight: .semibold) { $0.monospacedDigit() }
                .foregroundColor(TerminalColors.dimmedText)
                .frame(width: 16 * panelScale, alignment: .trailing)

            VStack(alignment: .leading, spacing: 2 * panelScale) {
                Text(option.label)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.primaryText)
                    .fixedSize(horizontal: false, vertical: true)
                if let description = option.description {
                    Text(description)
                        .panelFont(size: 11)
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(descriptionLines)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .contentShape(Rectangle())
    }

    private var accentColor: Color {
        ThemeStore.shared.resolved.palette.needsYouInk
    }
}

struct QuestionHintShake: GeometryEffect {
    var travelDistance: CGFloat = 4
    var cyclesPerUnit: CGFloat = 1.5
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(
            CGAffineTransform(
                translationX: travelDistance * sin(animatableData * .pi * 2 * cyclesPerUnit),
                y: 0
            )
        )
    }
}

/// A permission request's question is a command, so it is the hero in SF Mono 16 (18px in the lab); any other question is prose.
private struct QuestionTextRole: ViewModifier {
    let isCommand: Bool
    func body(content: Content) -> some View {
        if isCommand { content.panelFont(size: 16, weight: .medium, design: .monospaced) } else { content.panelFont(size: 12, weight: .medium) }
    }
}

/// On a card an option is a filled row, whether or not it can be pressed.
private struct ReadOnlyOptionFill: ViewModifier {
    let isOn: Bool
    @Environment(\.panelScale) private var panelScale

    func body(content: Content) -> some View {
        if isOn {
            content
                .padding(.horizontal, 11 * panelScale)
                .padding(.vertical, 8 * panelScale)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(cardLift, in: RoundedRectangle(cornerRadius: ThemeStore.shared.resolved.corners.radius(12) * panelScale, style: .continuous))
                .contentShape(Rectangle())
        } else {
            content
        }
    }
}
