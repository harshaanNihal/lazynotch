import Foundation

extension SessionStore {
    @discardableResult
    func answerPendingQuestions(
        in sessionKey: ProviderSessionKey,
        selectedOptionIndexesByQuestion: [Int: Int],
        customAnswersByQuestion: [Int: String] = [:],
        denyReason: String? = nil
    ) -> Bool {
        guard let session = sessions[sessionKey],
              let context = session.pendingQuestionResponseContext,
              !session.pendingQuestions.isEmpty else {
            return false
        }

        if context.kind == .permissionRequest {
            return answerPermissionRequest(
                session: session,
                context: context,
                selectedOptionIndexesByQuestion: selectedOptionIndexesByQuestion,
                denyReason: denyReason
            )
        }

        var answers: [String: String] = [:]
        for questionIndex in session.pendingQuestions.indices {
            if let customAnswer = customAnswersByQuestion[questionIndex]?.trimmingCharacters(in: .whitespacesAndNewlines),
               !customAnswer.isEmpty {
                let question = session.pendingQuestions[questionIndex]
                answers[question.question] = customAnswer
                continue
            }

            guard let optionIndex = selectedOptionIndexesByQuestion[questionIndex] else {
                return false
            }

            let question = session.pendingQuestions[questionIndex]
            guard question.options.indices.contains(optionIndex) else { return false }

            let option = question.options[optionIndex]
            guard !PendingQuestion.isFreeTextOptionLabel(option.label) else {
                return false
            }

            answers[question.question] = option.label
        }

        guard let responseData = HookInteractionResponse.makeAskUserQuestionResponse(
            hookEventName: context.hookEventName,
            toolInput: context.toolInput,
            answers: answers
        ) else {
            return false
        }

        guard HookInteractionResponseBroker.shared.submitResponse(
            responseData,
            for: context.requestId
        ) else {
            expireInteractionRequest(context.requestId)
            return false
        }

        let answered = session.pendingQuestions.filter { answers[$0.question] != nil }
        let singleOption = session.pendingQuestions.count == 1 && customAnswersByQuestion[0] == nil ? selectedOptionIndexesByQuestion[0] : nil
        let answer = SessionAnswer(
            id: SessionAnswer.landingId(requestId: context.requestId, optionIndex: singleOption),
            timestamp: Date(),
            text: SessionAnswer.questionText(answers: answered.compactMap { answers[$0.question] }, headers: answered.map(\.header))
        )
        apply(AgentObservation(sessionKey: sessionKey, context: nil, kind: .answered(answer, delivered: true)))
        return true
    }

    /// The only way voice answers anything, and the user's own words from the phone. `requestId` is the card that was there when the key went down; a
    /// permission request is never answered here, and the words are always the user's own answer.
    @discardableResult
    func answerQuestionByVoice(sessionKey: ProviderSessionKey, requestId: String, text: String) -> Bool {
        guard let session = sessions[sessionKey],
              let context = session.pendingQuestionResponseContext,
              context.requestId == requestId,
              context.kind == .askUserQuestion,
              session.pendingQuestions.count == 1,
              session.pendingQuestions[0].takesOwnAnswer,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return false
        }
        // No option index, ever: a permission card could only be answered by one.
        return answerPendingQuestions(in: sessionKey, selectedOptionIndexesByQuestion: [:], customAnswersByQuestion: [0: text])
    }

    /// The only way the phone answers a permission request: once or not at all, only the request it was shown, and
    /// never one that lazyNotch calls risky.
    @discardableResult
    func answerPermissionFromPhone(sessionKey: ProviderSessionKey, requestId: String, allow: Bool) -> Bool {
        guard let session = sessions[sessionKey],
              let context = session.pendingQuestionResponseContext,
              context.requestId == requestId,
              let risk = context.permissionRiskClassification(fallbackCwd: session.cwd)?.risk, risk != .danger,
              let index = session.pendingQuestions.first?.optionIndex(for: allow ? .allowOnce : .deny) else { return false }
        return answerPermissionRequest(session: session, context: context, selectedOptionIndexesByQuestion: [0: index], by: .phone)
    }

    /// The only way the phone answers a question: with one of its options, or the user's own words where it takes them.
    @discardableResult
    func answerQuestionFromPhone(sessionKey: ProviderSessionKey, requestId: String, option: Int?, text: String?) -> Bool {
        if let text { return answerQuestionByVoice(sessionKey: sessionKey, requestId: requestId, text: text) }
        guard let option, let session = sessions[sessionKey],
              let context = session.pendingQuestionResponseContext,
              context.requestId == requestId, context.kind == .askUserQuestion, session.pendingQuestions.count == 1 else { return false }
        return answerPendingQuestions(in: sessionKey, selectedOptionIndexesByQuestion: [0: option])
    }

    private func answerPermissionRequest(
        session: SessionData,
        context: PendingQuestionResponseContext,
        selectedOptionIndexesByQuestion: [Int: Int],
        by actor: ApprovalActor = .user,
        denyReason: String? = nil
    ) -> Bool {
        guard selectedOptionIndexesByQuestion.count == 1,
              let optionIndex = selectedOptionIndexesByQuestion[0],
              let question = session.pendingQuestions.first,
              question.options.indices.contains(optionIndex),
              let decision = question.decision(at: optionIndex),
              let responseData = HookInteractionResponse.makePermissionRequestResponse(
                decision: decision,
                hookEventName: context.hookEventName,
                toolInput: context.toolInput,
                permissionSuggestions: context.permissionSuggestions,
                denyReason: denyReason
              ) else {
            return false
        }

        guard HookInteractionResponseBroker.shared.submitResponse(
            responseData,
            for: context.requestId
        ) else {
            expireInteractionRequest(context.requestId)
            return false
        }

        let answer = recordApprovalDecision(
            session: session,
            context: context,
            decision: decision.approvalDecision,
            by: actor,
            optionIndex: optionIndex
        )
        apply(AgentObservation(sessionKey: session.sessionKey, context: nil, kind: .answered(answer, delivered: true)))
        return true
    }

    static func pendingPermissionSessions(from sessions: [SessionData]) -> [SessionData] {
        sessions.filter { session in
            !session.pendingQuestions.isEmpty &&
            session.pendingQuestionResponseContext?.kind == .permissionRequest
        }
    }

    static func approvableSafePermissionSessions(
        from sessions: [SessionData],
        excludedAccountKeys: Set<String> = ClaudeAccountStore.excludedKeys(),
        home: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> [SessionData] {
        let pending = pendingPermissionSessions(from: sessions)
        guard pending.count >= 2 else { return [] }

        return pending.filter { session in
            guard let context = session.pendingQuestionResponseContext else { return false }
            if session.capabilities.accounts {
                guard let configDirectory = session.claudeConfigDirectory else { return false }
                let accountKey = ClaudeAccountStore.key(for: configDirectory)
                guard !excludedAccountKeys.contains(accountKey) else { return false }
            }
            let classification = context.permissionRiskClassification(fallbackCwd: session.cwd, home: home)
            return classification?.risk == .safe
        }
    }

    @discardableResult
    func approveAllSafePermissionRequests(
        excludedAccountKeys: Set<String> = ClaudeAccountStore.excludedKeys(),
        home: String = FileManager.default.homeDirectoryForCurrentUser.path
    ) -> Int {
        let safeSessions = Self.approvableSafePermissionSessions(
            from: sortedSessions,
            excludedAccountKeys: excludedAccountKeys,
            home: home
        )
        var approvedCount = 0
        for session in safeSessions {
            guard let context = session.pendingQuestionResponseContext,
                  let allowOnceIndex = session.pendingQuestions.first?.optionIndex(for: .allowOnce) else {
                continue
            }
            if answerPermissionRequest(
                session: session,
                context: context,
                selectedOptionIndexesByQuestion: [0: allowOnceIndex],
                by: .approveAll
            ) {
                approvedCount += 1
            }
        }
        return approvedCount
    }

    /// The hook stopped waiting without an answer (its wait timed out), so the notch can no longer answer this card.
    /// Claude still asks in the terminal, so the card stays readable until the next real event moves the session on.
    func expireInteractionRequest(_ requestId: String) {
        guard let session = sessions.values.first(where: { $0.pendingQuestionResponseContext?.requestId == requestId }) else {
            return
        }
        apply(AgentObservation(sessionKey: session.sessionKey, context: nil, kind: .interactionExpired(requestId: requestId)))
    }

    @discardableResult
    func cancelPendingQuestion(in sessionKey: ProviderSessionKey) -> Bool {
        guard let session = sessions[sessionKey],
              !session.pendingQuestions.isEmpty else {
            return false
        }

        // .working only when the broker actually relays the deny back to the hook;
        // otherwise Claude isn't waiting on us, so drop to .idle.
        let context = session.pendingQuestionResponseContext
        let denySubmitted: Bool
        if let context,
           let responseData = Self.cancellationResponse(for: context) {
            denySubmitted = HookInteractionResponseBroker.shared.submitResponse(
                responseData,
                for: context.requestId
            )
        } else {
            denySubmitted = false
        }

        var answer: SessionAnswer?
        if denySubmitted, let context, context.kind == .permissionRequest {
            answer = recordApprovalDecision(
                session: session,
                context: context,
                decision: .deny,
                by: .collapsed
            )
        }

        apply(AgentObservation(sessionKey: session.sessionKey, context: nil, kind: .answered(answer, delivered: denySubmitted)))
        return true
    }

    /// Logs the decision and returns the feed line it becomes; the reducer records that line.
    private func recordApprovalDecision(
        session: SessionData,
        context: PendingQuestionResponseContext,
        decision: ApprovalDecision,
        by actor: ApprovalActor,
        optionIndex: Int? = nil
    ) -> SessionAnswer {
        let answer = SessionAnswer(
            id: SessionAnswer.landingId(requestId: context.requestId, optionIndex: optionIndex),
            timestamp: Date(),
            text: SessionAnswer.permissionText(decision: decision, tool: context.tool)
        )
        let effectiveCwd = context.effectiveCwd(fallback: session.cwd)
        let rawInput = context.toolInput?.mapValues(\.value)
        let risk = PermissionRisk.classify(
            tool: context.tool,
            toolInput: rawInput,
            cwd: effectiveCwd
        ).risk
        let summary = ApprovalLog.makeSummary(tool: context.tool, toolInput: rawInput)
        // Long inline commands stay out of the log; a rule too long to show is not worth counting.
        let remembered = HookInteractionResponse.rememberedRule(context.permissionSuggestions)
            .flatMap { $0.key.count <= 200 ? $0 : nil }
        dependencies.approvalLog.append(ApprovalRecord(
            time: Date(),
            provider: session.provider,
            sessionId: session.rawSessionId,
            cwd: effectiveCwd,
            tool: context.tool,
            risk: risk,
            decision: decision,
            by: actor,
            summary: summary,
            rule: remembered?.key,
            ruleDestination: remembered?.destination
        ))
        return answer
    }

    private static func cancellationResponse(for context: PendingQuestionResponseContext) -> Data? {
        switch context.kind {
        case .askUserQuestion:
            HookInteractionResponse.makeAskUserQuestionCancellationResponse(
                hookEventName: context.hookEventName
            )
        case .permissionRequest:
            HookInteractionResponse.makePermissionRequestResponse(
                decision: .deny,
                hookEventName: context.hookEventName,
                toolInput: context.toolInput,
                permissionSuggestions: context.permissionSuggestions
            )
        }
    }

    static func parseQuestions(from toolInput: [String: AnyCodable]?) -> [PendingQuestion] {
        guard let input = toolInput?.mapValues({ $0.value }),
              let questions = input["questions"] as? [[String: Any]] else { return [] }

        return questions.compactMap { q in
            guard let questionText = q["question"] as? String else { return nil }
            let header = q["header"] as? String
            let rawOptions = q["options"] as? [[String: Any]] ?? []
            let options = rawOptions.compactMap { opt -> (label: String, description: String?)? in
                guard let label = opt["label"] as? String else { return nil }
                return (label: label, description: opt["description"] as? String)
            }
            return PendingQuestion(
                question: questionText,
                header: header,
                options: Self.optionsWithFreeTextChoice(options)
            )
        }
    }

    private static func optionsWithFreeTextChoice(
        _ options: [(label: String, description: String?)]
    ) -> [(label: String, description: String?)] {
        let regularOptions = options.filter { !PendingQuestion.isFreeTextOptionLabel($0.label) }
        return regularOptions + [(label: PendingQuestion.freeTextOptionLabel, description: nil)]
    }

    private static let localSlashCommands: Set<String> = [
        "/clear", "/help", "/cost", "/status",
        "/vim", "/fast", "/model", "/login", "/logout",
    ]

    static func isLocalSlashCommand(_ prompt: String?) -> Bool {
        guard let prompt, prompt.hasPrefix("/") else { return false }
        let command = String(prompt.prefix(while: { !$0.isWhitespace }))
        return localSlashCommands.contains(command)
    }

    static func buildPermissionQuestion(
        provider: AgentProvider,
        tool: String?,
        toolInput: [String: AnyCodable]?,
        permissionSuggestions: [AnyCodable]?
    ) -> PendingQuestion {
        let toolName = tool ?? String(localized: "Tool", comment: "Stands in for the tool's name in a permission request that doesn't give one.")
        let input = toolInput?.mapValues { $0.value }
        let description = Self.permissionQuestionText(provider: provider, tool: tool, toolInput: input)
        var options: [(label: String, description: String?)] = [
            (label: PermissionRequestDecision.allowOnceLabel, description: nil),
        ]
        var decisions: [PermissionRequestDecision] = [.allowOnce]
        if HookInteractionResponse.hasRememberablePermissionSuggestion(permissionSuggestions) {
            options.append((
                label: PermissionRequestDecision.allowAndRememberLabel,
                description: HookInteractionResponse.rememberedRuleDescription(permissionSuggestions)
            ))
            decisions.append(.allowAndRemember)
        }
        options.append((label: PermissionRequestDecision.denyLabel, description: nil))
        decisions.append(.deny)

        return PendingQuestion(
            question: description ?? String(localized: "\(toolName) wants to proceed", comment: "A permission request for a tool call; the argument is the tool's name."),
            header: tool.map { String(localized: "Permission Request") + " · " + $0 } ?? String(localized: "Permission Request"),
            options: options,
            planPreview: tool == "ExitPlanMode" ? (input?["plan"] as? String) : nil,
            diffPreview: DiffPeek.lines(tool: tool, toolInput: input),
            decisions: decisions
        )
    }

    private static func permissionQuestionText(
        provider: AgentProvider,
        tool: String?,
        toolInput: [String: Any]?
    ) -> String? {
        // Only where the text can't come from a tool the user is about to allow: a wait without a tool, or Codex.
        if provider == .codex || tool == nil,
           let justification = toolInput?["justification"] as? String,
           !justification.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return justification
        }

        return SessionEvent.deriveDescription(tool: tool, toolInput: toolInput)
    }
}
