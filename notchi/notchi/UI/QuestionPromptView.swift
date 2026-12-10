import AppKit
import SwiftUI

struct QuestionPromptView: View {
    @Environment(\.panelScale) private var panelScale

    let questions: [PendingQuestion]
    let provider: AgentProvider
    let responseHint: String?
    let permissionRisk: (risk: PermissionRisk, reason: String)?
    /// The request and namespace the chosen option morphs into its feed row through; nil without full motion.
    let answerLanding: (requestId: String, namespace: Namespace.ID)?
    let onSubmitAnswers: (([Int: Int], [Int: String]) -> Bool)?
    /// The agent asked for a tool permission, not an ordinary question. Only answerable in place.
    private let isPermissionRequest: Bool
    let onAnswerInAgent: (() -> Void)?
    @State private var submitFailed = false
    @State private var currentIndex = 0
    @State private var answers = QuestionAnswers()
    @State private var editingFreeTextQuestionIndex: Int?
    @State private var hoveredOptionIndex: Int?
    @State private var pressedOptionIndex: Int?
    @State private var isSubmitting = false
    @State private var focusedFreeTextQuestionIndex: Int?
    @State private var responseHintShakePhase: CGFloat = 0
    /// Hold to allow: the row being held, and how far its amber sweep has filled.
    @State private var holdingIndex: Int?
    @State private var holdProgress: CGFloat = 0
    @State private var holdTask: Task<Void, Never>?
    @State private var keyUpMonitor: Any?
    /// The key holding the sweep, or nil when the pointer is.
    @State private var heldKeyCode: UInt16?
    /// Two-step confirm: the row whose first click is waiting for a second.
    @State private var armedIndex: Int?
    @State private var armTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    private var motionOff: Bool { reduceMotion || ThemeStore.shared.resolved.motion == .still }
    private var pressAnimation: Animation? { Motion.press(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion) }
    private var hoverEase: Animation? { motionOff ? nil : .easeOut(duration: 0.12) }

    init(
        questions: [PendingQuestion],
        provider: AgentProvider = .claude,
        responseHint: String? = nil,
        permissionRisk: (risk: PermissionRisk, reason: String)? = nil,
        isPermissionRequest: Bool = false,
        answerLanding: (requestId: String, namespace: Namespace.ID)? = nil,
        onSubmitAnswers: (([Int: Int], [Int: String]) -> Bool)? = nil,
        onAnswerInAgent: (() -> Void)? = nil
    ) {
        self.questions = questions
        self.provider = provider
        self.responseHint = responseHint
        self.permissionRisk = permissionRisk
        self.answerLanding = answerLanding
        self.onSubmitAnswers = onSubmitAnswers
        self.isPermissionRequest = isPermissionRequest && onSubmitAnswers != nil
        self.onAnswerInAgent = onAnswerInAgent
    }

    private var clampedIndex: Int {
        min(currentIndex, questions.count - 1)
    }

    private var current: PendingQuestion {
        questions[clampedIndex]
    }

    private var hasMultipleQuestions: Bool {
        questions.count > 1
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            questionHeader
                .padding(.bottom, 5)
            questionText
                .padding(.bottom, 6)
            if let plan = current.planPreview {
                planPreview(plan)
                    .padding(.bottom, 6)
            }
            if let diff = current.diffPreview {
                diffPeek(diff)
                    .padding(.bottom, 6)
            }
            optionsList
            if showsKeyHints {
                keyHints
                    .padding(.top, 7 * panelScale)
            }
            if let responseHint {
                Text(responseHint)
                    .panelFont(size: 10, weight: .medium) { $0.italic() }
                    .foregroundColor(TerminalColors.secondaryText)
                    .padding(.top, 7)
                    .modifier(QuestionHintShake(animatableData: responseHintShakePhase))
                if let onAnswerInAgent {
                    Button(action: onAnswerInAgent) {
                        Text("Answer in \(provider.displayName)")
                            .panelFont(size: 11, weight: .semibold)
                            .foregroundColor(accentColor)
                            .padding(.vertical, 3 * panelScale)
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 3 * panelScale)
                }
            }
            if submitFailed {
                Text("Couldn't send. Answer in the terminal (⌘J).")
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .padding(.top, 7 * panelScale)
                    .modifier(QuestionHintShake(animatableData: responseHintShakePhase))
            }
        }
        .padding(10 * panelScale)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(TerminalColors.subtleBackground)
        .clipShape(RoundedRectangle(cornerRadius: themedRadius(8)))
        .padding(.vertical, 4)
        .onChange(of: questions.map(\.question)) {
            resetAnswerState()
        }
        .onChange(of: pressedOptionIndex) { _, index in
            if let index, !confirmsTwice, current.options.indices.contains(index), isGuardedAllow(current.options[index].label) {
                beginHold(index)
            } else if holdingIndex != nil {
                endHold()
            }
        }
        .onDisappear { endHold(); disarm() }
        .onReceive(NotificationCenter.default.publisher(for: .notchiQuestionOptionShortcut)) { notification in
            guard let optionNumber = notification.object as? Int else { return }
            // The panel posts every key repeat; a key still held after its card answered must not answer the next one.
            let event = NSApp.currentEvent
            if let event, event.type == .keyDown, event.isARepeat { return }
            // Same rule as ⌘↩: a danger-classified permission can't be allowed with a single keystroke.
            // Holding its number key fills the sweep instead.
            if current.options.indices.contains(optionNumber - 1),
               isGuardedAllow(current.options[optionNumber - 1].label) {
                guard let event, event.type == .keyDown else { return }
                if confirmsTwice {
                    confirmTwice(optionNumber - 1)
                } else {
                    holdKey(optionNumber - 1, keyCode: event.keyCode)
                }
                return
            }
            selectOption(index: optionNumber - 1)
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckApprovePermission)) { _ in
            guard isPermissionRequest,
                  permissionRisk?.risk != .danger,
                  let index = current.options.firstIndex(where: { $0.label == PermissionRequestDecision.allowOnceLabel }) else {
                return
            }
            selectOption(index: index)
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckDenyPermission)) { _ in
            guard isPermissionRequest,
                  let index = current.options.firstIndex(where: { $0.label == PermissionRequestDecision.denyLabel }) else {
                return
            }
            selectOption(index: index)
        }
    }

    /// Real permission requests only; a danger request keeps just its "Hold to allow".
    private var showsKeyHints: Bool {
        isPermissionRequest && permissionRisk?.risk != .danger && AppSettings.showKeysOnRequestCards()
    }

    private var keyHints: some View {
        let showsAllReadOnly = !SessionStore.approvableSafePermissionSessions(from: SessionStore.shared.sortedSessions).isEmpty
        // ⌘↩ and ⌘⌫ already sit on the Yes and No rows, so the line only names the keys shown nowhere else.
        let hints: [(keys: String, label: String)] = [
            ("⌘J", String(localized: "Terminal")),
        ] + (showsAllReadOnly ? [("⇧⌘↩", String(localized: "all read-only"))] : [])
        return HStack(spacing: 6) {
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

    private var questionHeader: some View {
        HStack(spacing: 6) {
            if let header = current.header {
                Text(header)
                    .panelKicker()
                    .foregroundColor(accentColor)
            }

            if hasMultipleQuestions {
                Text("(\(clampedIndex + 1)/\(questions.count))")
                    .panelFont(size: 10, weight: .medium) { $0.monospacedDigit() }
                    .foregroundColor(TerminalColors.secondaryText)
            }

            Spacer()

            riskChipView

            if hasMultipleQuestions {
                paginationControls
            }
        }
    }

    @ViewBuilder
    private var riskChipView: some View {
        if let permissionRisk {
            switch permissionRisk.risk {
            case .safe:
                riskChip(text: String(localized: "Read-only"), color: NightPalette.glowInk)
            case .danger:
                riskChip(text: permissionRisk.reason, color: TerminalColors.red)
            case .review:
                EmptyView()
            }
        }
    }

    private func riskChip(text: String, color: Color) -> some View {
        Text(text)
            .panelFont(size: 10, weight: .medium)
            .foregroundColor(color)
            .lineLimit(1)
            .truncationMode(.tail)
            .padding(.horizontal, 6 * panelScale)
            .padding(.vertical, 2 * panelScale)
            // On Daylight's card a 15% wash of the ink drops it to 3.9-4.1:1; 6% holds 4.5:1.
            .background(color.opacity(ThemeStore.shared.resolved.colorScheme == .light ? 0.06 : 0.15))
            .clipShape(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous))
            .accessibilityLabel(text)
    }

    private var paginationControls: some View {
        HStack(spacing: 2) {
            Button(action: { showQuestion(at: currentIndex - 1) }) {
                Image(systemName: "chevron.left")
                    .panelFont(size: 9, weight: .semibold)
                    .foregroundColor(currentIndex > 0 ? TerminalColors.primaryText : TerminalColors.dimmedText)
                    .frame(width: 20 * panelScale, height: 20 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Previous question"))
            .disabled(isSubmitting || currentIndex == 0)

            Button(action: { showQuestion(at: currentIndex + 1) }) {
                Image(systemName: "chevron.right")
                    .panelFont(size: 9, weight: .semibold)
                    .foregroundColor(currentIndex < questions.count - 1 ? TerminalColors.primaryText : TerminalColors.dimmedText)
                    .frame(width: 20 * panelScale, height: 20 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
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
                .padding(6)
        }
        .frame(maxHeight: 110 * panelScale)
        .background(NightPalette.well)
        .clipShape(RoundedRectangle(cornerRadius: themedRadius(6)))
    }

    private func diffPeek(_ lines: [DiffPeek.Line]) -> some View {
        VStack(alignment: .leading, spacing: 1) {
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
        .padding(6)
        // Added lines in green are 4.26:1 on Daylight's well; its ground holds 4.9:1.
        .background(ThemeStore.shared.resolved.colorScheme == .light ? ThemeStore.shared.resolved.palette.ground : NightPalette.well)
        .clipShape(RoundedRectangle(cornerRadius: themedRadius(6)))
        .accessibilityElement(children: .contain)
    }

    private var questionText: some View {
        Text(SetupState.abbreviatingHomeInText(current.question))
            .modifier(QuestionTextRole(isCommand: isPermissionRequest))
            .foregroundColor(TerminalColors.primaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var optionsList: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(current.options.enumerated()), id: \.offset) { index, option in
                let isInteractive = onSubmitAnswers != nil
                let isFreeTextOption = PendingQuestion.isFreeTextOptionLabel(option.label)

                if isInteractive, !isFreeTextOption {
                    let isGuarded = isGuardedAllow(option.label)
                    Button {
                        // A held row answers when its sweep fills; the click that ends the hold must not answer early.
                        if !isGuarded {
                            selectOption(index: index)
                        } else if confirmsTwice {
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
                    .buttonStyle(.plain)
                    .disabled(isSubmitting)
                    .simultaneousGesture(pressGesture(for: index))
                    .accessibilityHint(isGuarded ? String(localized: "Needs a second click to allow") : "")
                    // Voice Control and Switch Control can't hold, so their press takes the two-step path.
                    .accessibilityAction {
                        if isGuarded { confirmTwice(index) } else { selectOption(index: index) }
                    }
                } else if isInteractive {
                    if editingFreeTextQuestionIndex == clampedIndex {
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
                        .buttonStyle(.plain)
                        .simultaneousGesture(pressGesture(for: index))
                    }
                } else {
                    optionRow(index: index, option: option)
                        .onTapGesture {
                            wiggleResponseHint()
                        }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func optionChrome(index: Int, isSelected: Bool, isPressed: Bool, holdProgress: CGFloat?, clearsPressOnExit: Bool) -> QuestionOptionChrome {
        let isHovered = hoveredOptionIndex == index
        return QuestionOptionChrome(
            index: index,
            style: QuestionOptionStyle(isHovered: isHovered, isSelected: isSelected, isPressed: isPressed, accent: accentColor, deepAccent: deepAccentColor),
            sweepColor: accentColor,
            holdProgress: holdProgress,
            isHovered: isHovered,
            isPressed: isPressed,
            hoverEase: hoverEase,
            pressAnimation: pressAnimation,
            onHover: { isHovering in
                if isHovering {
                    hoveredOptionIndex = index
                } else if hoveredOptionIndex == index {
                    hoveredOptionIndex = nil
                    if clearsPressOnExit { pressedOptionIndex = nil }
                }
            }
        )
    }

    private func freeTextInputRow(
        index: Int,
        option: (label: String, description: String?)
    ) -> some View {
        let questionIndex = clampedIndex
        let answer = answers.custom(for: questionIndex) ?? ""
        let isSelected = !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return HStack(alignment: .center, spacing: 9) {
            VStack(alignment: .leading, spacing: 3) {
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

            Spacer(minLength: 8)

            Button {
                submitFreeTextAnswer(answer, for: questionIndex)
            } label: {
                Image(systemName: "arrow.turn.down.left")
                    .panelFont(size: 9, weight: .semibold)
                    .foregroundColor(isSelected ? TerminalColors.primaryText : TerminalColors.dimmedText)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Submit answer"))
            .disabled(!isSelected || isSubmitting)
        }
        .modifier(optionChrome(index: index, isSelected: isSelected, isPressed: false, holdProgress: nil, clearsPressOnExit: false))
        .onAppear {
            focusedFreeTextQuestionIndex = questionIndex
        }
    }

    private func highlightedOptionRow(
        index: Int,
        option: (label: String, description: String?),
        isSelected: Bool = false,
        isPressed: Bool = false
    ) -> some View {
        HStack(alignment: .center, spacing: 9) {
            VStack(alignment: .leading, spacing: 2) {
                // Display only: answers match the option's own label.
                Text(armedIndex == index ? String(localized: "Click again to allow") : option.label)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.primaryText)
                if let description = option.description {
                    Text(description)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(2)
                }
            }

            if isGuardedAllow(option.label), !confirmsTwice {
                Spacer(minLength: 8)
                Text("Hold to allow")
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .fixedSize()
            } else if let shortcutSymbols = permissionShortcutSymbols(for: option.label) {
                Spacer(minLength: 8)
                HStack(spacing: 1) {
                    ForEach(shortcutSymbols, id: \.self) { symbol in
                        Image(systemName: symbol)
                    }
                }
                .panelFont(size: 10, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)
            }
        }
        .modifier(optionChrome(index: index, isSelected: isSelected, isPressed: isPressed, holdProgress: holdingIndex == index ? holdProgress : nil, clearsPressOnExit: true))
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
                pressedOptionIndex = nil
            }
    }

    /// Reduce Motion, Still and VoiceOver get a second click in place of the sweep.
    private var confirmsTwice: Bool { motionOff || voiceOverEnabled }

    static let holdDuration: TimeInterval = 0.6

    /// A danger-rated permission's allow options need a deliberate act: a 0.6s hold, or two clicks.
    static func needsDeliberateAllow(label: String, risk: PermissionRisk?) -> Bool {
        risk == .danger
            && (label == PermissionRequestDecision.allowOnceLabel || label == PermissionRequestDecision.allowAndRememberLabel)
    }

    private func isGuardedAllow(_ label: String) -> Bool {
        isPermissionRequest && Self.needsDeliberateAllow(label: label, risk: permissionRisk?.risk)
    }

    private func beginHold(_ index: Int) {
        holdTask?.cancel()
        if holdingIndex != index { holdProgress = 0 }
        holdingIndex = index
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

    /// Reads the hardware, not the events, so a hold completes only while the key or button is really down.
    private var isStillHeld: Bool {
        if let heldKeyCode {
            return CGEventSource.keyState(.combinedSessionState, key: CGKeyCode(heldKeyCode))
        }
        return NSEvent.pressedMouseButtons & 1 != 0
    }

    /// Drains whatever the sweep had filled; a completed hold has already answered.
    private func endHold() {
        holdTask?.cancel()
        holdTask = nil
        if let keyUpMonitor { NSEvent.removeMonitor(keyUpMonitor) }
        keyUpMonitor = nil
        heldKeyCode = nil
        withAnimation(motionOff ? nil : .easeOut(duration: 0.25)) { holdProgress = 0 }
    }

    /// The panel only forwards key-downs, so the matching key-up is watched for just as long as the hold.
    private func holdKey(_ index: Int, keyCode: UInt16) {
        if let keyUpMonitor { NSEvent.removeMonitor(keyUpMonitor) }
        keyUpMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyUp) { event in
            if event.keyCode == keyCode, pressedOptionIndex == index {
                pressedOptionIndex = nil
            }
            return event
        }
        heldKeyCode = keyCode
        pressedOptionIndex = index
    }

    private func confirmTwice(_ index: Int) {
        guard !isSubmitting else { return }
        if armedIndex == index {
            disarm()
            selectOption(index: index)
            return
        }
        armedIndex = index
        AccessibilityNotification.Announcement(String(localized: "Click again to allow")).post()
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
        guard responseHint != nil || submitFailed else { return }
        withAnimation(motionOff ? nil : .easeInOut(duration: 0.28)) {
            responseHintShakePhase += 1
        }
    }

    private func showQuestion(at index: Int) {
        disarm()
        currentIndex = min(max(0, index), questions.count - 1)
        hoveredOptionIndex = nil
        pressedOptionIndex = nil
        focusedFreeTextQuestionIndex = editingFreeTextQuestionIndex == currentIndex ? currentIndex : nil
    }


    private func resetAnswerState() {
        currentIndex = 0
        answers = QuestionAnswers()
        editingFreeTextQuestionIndex = nil
        focusedFreeTextQuestionIndex = nil
        hoveredOptionIndex = nil
        pressedOptionIndex = nil
        isSubmitting = false
        submitFailed = false
        endHold()
        disarm()
        holdingIndex = nil
    }

    private func optionRow(
        index: Int,
        option: (label: String, description: String?)
    ) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text("\(index + 1).")
                .panelFont(size: 11, weight: .semibold) { $0.monospacedDigit() }
                .foregroundColor(accentColor)
                .frame(width: 16, alignment: .trailing)

            VStack(alignment: .leading, spacing: 1) {
                Text(option.label)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.primaryText)
                if let description = option.description {
                    Text(description)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                        .lineLimit(2)
                }
            }
        }
        .contentShape(Rectangle())
    }

    private var accentColor: Color {
        ThemeStore.shared.resolved.palette.needsYouInk
    }

    private var deepAccentColor: Color {
        NightPalette.needsYou
    }

    private func permissionShortcutSymbols(for optionLabel: String) -> [String]? {
        guard isPermissionRequest else { return nil }
        if optionLabel == PermissionRequestDecision.allowOnceLabel, permissionRisk?.risk != .danger {
            return ["command", "return"]
        }
        if optionLabel == PermissionRequestDecision.denyLabel {
            return ["command", "delete.left"]
        }
        return nil
    }
}

private struct QuestionHintShake: GeometryEffect {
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

/// A permission request's question is a command, so it is machine text; any other question is prose.
private struct QuestionTextRole: ViewModifier {
    let isCommand: Bool
    func body(content: Content) -> some View {
        if isCommand { content.panelMachineText() } else { content.panelFont(size: 12, weight: .medium) }
    }
}
