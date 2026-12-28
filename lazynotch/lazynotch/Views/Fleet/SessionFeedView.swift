import AppKit
import SwiftUI

enum ActivityItem: Identifiable {
    case tool(SessionEvent)
    case assistant(AssistantMessage)
    case answer(SessionAnswer)
    /// A helper (subagent), shown in place of the Agent call that started it.
    case helper(Subagent)
    /// The older calls of a long run of tools, folded to one line.
    case earlierTools([SessionEvent])

    var id: String {
        switch self {
        case .tool(let event): return "tool-\(event.id.uuidString)"
        case .assistant(let msg): return "assistant-\(msg.id)"
        case .answer(let answer): return answer.id
        case .helper(let helper): return "helper-\(helper.id)"
        case .earlierTools(let events): return "earlier-\(events.first?.id.uuidString ?? "")"
        }
    }

    var timestamp: Date {
        switch self {
        case .tool(let event): return event.timestamp
        case .assistant(let msg): return msg.timestamp
        case .answer(let answer): return answer.timestamp
        case .helper(let helper): return helper.startedAt
        case .earlierTools(let events): return events.first?.timestamp ?? .distantPast
        }
    }

    /// Helpers and folded runs draw no marker on Neo Mirai's rail.
    var isOffRail: Bool {
        switch self {
        case .helper, .earlierTools: true
        case .tool, .assistant, .answer: false
        }
    }

    var neoRailEntry: NeoRailFeedEntry {
        let isFinished: Bool
        if case .tool(let event) = self { isFinished = event.status != .running } else { isFinished = true }
        return NeoRailFeedEntry(id: id, timestamp: timestamp, isFinished: isFinished)
    }
}

extension View {
    /// A card's one headline: 18pt, in New York unless the pack's headlines follow its own face.
    func askCardHeadline() -> some View {
        panelFont(size: 18, weight: .semibold, design: ThemeStore.shared.resolved.typography.headlineFollowsPack ? nil : .serif)
            .foregroundColor(ThemeStore.shared.resolved.palette.inkPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    /// A field sunk into a card: the card's own fill is the well, so the field takes the ground, edged for outline cards.
    func askSink(radius: CGFloat) -> some View {
        let theme = ThemeStore.shared.resolved
        let shape = RoundedRectangle(cornerRadius: theme.corners.radius(radius), style: .continuous)
        return background(shape.fill(theme.palette.ground))
            .overlay(shape.strokeBorder(theme.palette.inkPrimary.opacity(0.08), lineWidth: 1).allowsHitTesting(false))
    }
}

/// A filled row or box standing out from a card.
@MainActor var askCardLift: Color { ThemeStore.shared.resolved.palette.inkPrimary.opacity(0.07) }

/// One session's feed: its header row, the scrolling activity, and the pending question card.
struct SessionFeedView: View {
    let session: SessionData
    let sessionStore: SessionStore
    /// The card's chosen option and the feed row it becomes share this; nil when the option should not morph.
    let answerNamespace: Namespace.ID?
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @State private var feedEdges = FeedEdges()
    /// Bumped by each answer sent from the card; switching sessions also changes the last answer, so it can't drive this.
    @State private var sentAnswers = 0
    @Environment(\.cardPage) private var cardPage

    private struct FeedEdges: Equatable {
        var top = false
        var bottom = false
    }

    private var motionOff: Bool { reduceMotion || ThemeStore.shared.resolved.motion == .still }

    private var answerAnimation: Animation? {
        let style = ThemeStore.shared.resolved.motion
        if style == .still { return nil }
        return reduceMotion ? .easeInOut(duration: 0.2) : Motion.select(style, reduceMotion: isAnimationPaused)
    }

    private var unifiedActivityItems: [ActivityItem] {
        Self.activityItems(for: session, delegates: sessionStore.t3DelegateHelpers(of: session))
    }

    /// The feed in time order. A helper's row replaces the parent's Agent call that started it; T3 Code
    /// delegates, which are sessions of their own, join as helper rows too.
    static func activityItems(for session: SessionData, delegates: [Subagent] = []) -> [ActivityItem] {
        let helpers = session.feedHelpers + delegates
        let spawnCalls = Set(helpers.compactMap(\.spawnToolUseId))
        let toolItems = session.recentEvents
            .filter { event in event.toolUseId.map { !spawnCalls.contains($0) } ?? true }
            .map { ActivityItem.tool($0) }
        let messageItems = session.recentAssistantMessages.map { ActivityItem.assistant($0) }
        let answerItems = session.recentAnswers.map { ActivityItem.answer($0) }
        let helperItems = helpers.map { ActivityItem.helper($0) }
        return (toolItems + messageItems + answerItems + helperItems).sorted { $0.timestamp < $1.timestamp }
    }

    /// How many of a run's newest calls stay in view, and the fewest older ones worth folding.
    private static let shownToolCalls = 2

    /// Folds all but the newest calls of each unbroken run of tools, so the messages carry the feed. A call still running never folds.
    static func foldingToolRuns(_ items: [ActivityItem]) -> [ActivityItem] {
        var result: [ActivityItem] = []
        var run: [SessionEvent] = []
        func closeRun() {
            let older = run.dropLast(shownToolCalls).filter { $0.status != .running }
            if older.count >= shownToolCalls {
                result.append(.earlierTools(older))
                let folded = Set(older.map(\.id))
                run.removeAll { folded.contains($0.id) }
            }
            result += run.map(ActivityItem.tool)
            run = []
        }
        for item in items {
            if case .tool(let event) = item {
                run.append(event)
            } else {
                closeRun()
                result.append(item)
            }
        }
        closeRun()
        return result
    }

    /// A T3 Code delegate's row opens its own feed; a helper's row has none to open.
    private func openDelegate(_ id: String) -> (() -> Void)? {
        guard sessionStore.sessions.values.contains(where: { $0.id == id }) else { return nil }
        return { _ = sessionStore.selectSession(matchingStableId: id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let activityItems = Self.foldingToolRuns(unifiedActivityItems)
            let newestReplyId = session.recentAssistantMessages.last?.id
            // Neo Mirai's rail needs each row's neighbours, which only the whole list knows.
            let neoRailPositions = NeoRail.isEnabled ? NeoRail.positions(in: activityItems.filter { !$0.isOffRail }.map(\.neoRailEntry)) : nil
            VStack(alignment: .leading, spacing: 0) {
                SessionFeedHeader(session: session, sessionStore: sessionStore)
                    .padding(.top, 4 * panelScale)
                    .padding(.bottom, 6 * panelScale)

                // An empty feed has nothing to scroll: no view, so a pending request follows the title instead of a void.
                if hasFeedRows(activityItems) {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 0) {
                            if session.lastUserPrompt != nil || session.lastUserPromptHasAttachments {
                                UserPromptBubbleView(
                                    text: session.lastUserPrompt,
                                    hasOtherAttachments: session.lastUserPromptHasOtherAttachments,
                                    imageAttachments: session.lastUserPromptImageAttachments,
                                    // Until the agent has said more than a line back, the message has the room to itself.
                                    lineLimit: activityItems.count <= 1 ? 10 : 5
                                )
                                // Scrolled down to a strip too thin to read, it goes entirely; the last whole line keeps it.
                                .visualEffect { [panelScale, onCard = cardPage != nil] content, proxy in
                                    let frame = proxy.frame(in: .scrollView)
                                    // On a card a one-line message that hasn't been scrolled stays, however short it is.
                                    let visible: CGFloat = onCard && frame.minY >= 0 ? 1 : (frame.maxY / panelScale - 32) / 8
                                    return content.opacity(Double(min(max(visible, 0), 1)))
                                }
                                .padding(.bottom, 8 * panelScale)
                            }

                            ForEach(activityItems) { item in
                                let rail = neoRailPositions.map { $0[item.id] ?? .standalone }
                                switch item {
                                case .tool(let event):
                                    ActivityRowView(event: event, neoRail: rail)
                                        .id(item.id)
                                case .assistant(let message):
                                    AssistantTextRowView(message: message, neoRail: rail, isNewest: message.id == newestReplyId) { isExpanded in
                                        scrollActivityItem(
                                            item.id,
                                            expanded: isExpanded,
                                            proxy: proxy
                                        )
                                    }
                                    .id(item.id)
                                case .answer(let answer):
                                    AnswerRowView(answer: answer, neoRail: rail)
                                        .modifier(MatchedLanding(id: answer.id, namespace: answerNamespace))
                                        .id(item.id)
                                case .helper(let helper):
                                    HelperRowView(helper: helper, onOpen: openDelegate(helper.id))
                                        .id(item.id)
                                case .earlierTools(let events):
                                    EarlierToolsRowView(events: events)
                                        .id(item.id)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // Nearer than the strip's pop, so the card and its answer row move on select.
                        .animation(answerAnimation, value: sentAnswers)
                    }
                    // A card has a set height, so the feed takes what is left of it and the reply field stays at the bottom.
                    .frame(maxHeight: cardPage == nil ? ExpandedPanelView.feedMaxHeight(panelScale: panelScale) : .infinity)
                    .onScrollGeometryChange(for: FeedEdges.self) { geo in
                        FeedEdges(
                            top: geo.contentOffset.y > 1,
                            bottom: geo.contentOffset.y + geo.containerSize.height < geo.contentSize.height - 1
                        )
                    } action: { _, new in
                        if feedEdges != new { feedEdges = new }
                    }
                    .mask {
                        GeometryReader { geo in
                            let stop = min(16 * panelScale, geo.size.height / 4) / max(geo.size.height, 1)
                            LinearGradient(
                                stops: [
                                    .init(color: feedEdges.top ? .clear : .black, location: 0),
                                    .init(color: .black, location: stop),
                                    .init(color: .black, location: 1 - stop),
                                    .init(color: feedEdges.bottom ? .clear : .black, location: 1),
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                    }
                    .onAppear {
                        if let lastItem = activityItems.last {
                            proxy.scrollTo(lastItem.id, anchor: .bottom)
                        }
                    }
                    .onChange(of: activityItems.last?.id) { _, newId in
                        if let id = newId {
                            withAnimation(motionOff ? nil : .easeOut(duration: 0.2)) {
                                proxy.scrollTo(id, anchor: .bottom)
                            }
                        }
                    }
                }
                }

                // Pinned below the feed, outside its edge fade: a request is never masked.
                let questions = session.pendingQuestions
                if !questions.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        ScrollsWhenTall {
                            SessionRequestCard(session: session, sessionStore: sessionStore, answerNamespace: answerNamespace) { waitingBefore in
                                sentAnswers += 1
                                goToNextWaiting(after: session.id, waiting: waitingBefore)
                            }
                        }
                        waitingFooter
                    }
                    // The card gets the height first; the feed above yields.
                    .layoutPriority(1)
                    // Nearer than the strip's pop, so the card and its answer row move on select.
                    .animation(answerAnimation, value: sentAnswers)
                }
            }
            .transition(.opacity)
        }
        // Over the spacer the host puts under the feed.
        .layoutPriority(cardPage == nil ? 0 : 1)
        // Its feed is on screen: the finished turn is seen. A feed that only filled the panel by default among several
        // agents (nothing chosen) doesn't count, so opening the panel alone leaves the mark.
        .onAppear(perform: markSeenIfChosen)
        .onChange(of: session.unseen) { markSeenIfChosen() }
    }

    private func markSeenIfChosen() {
        guard session.unseen != nil,
              sessionStore.selectedSessionKey == session.sessionKey || sessionStore.sessions.count == 1 else { return }
        sessionStore.markSeen(session.sessionKey)
    }

    private func hasFeedRows(_ items: [ActivityItem]) -> Bool {
        !items.isEmpty || session.lastUserPrompt != nil || session.lastUserPromptHasAttachments
    }

    /// A helper's card is headed by the helper's name, so you know which part of the work is asking.
    static func headed(_ questions: [PendingQuestion], by helper: Subagent?) -> [PendingQuestion] {
        guard let helper else { return questions }
        return questions.map { question in
            var headed = PendingQuestion(question: question.question, header: helper.label, options: question.options)
            headed.planPreview = question.planPreview
            headed.diffPreview = question.diffPreview
            headed.decisions = question.decisions
            return headed
        }
    }

    static func waitingIds(_ sessionStore: SessionStore) -> [String] {
        sessionStore.sortedSessions.filter { $0.state.task == .waiting }.map(\.id)
    }

    private var advancesAfterAnswer: Bool {
        PanelOpenOrigin.shared.openedByNextWaiting && AppSettings.advanceToNextWaiting()
    }

    /// Only for a panel opened by the next-waiting shortcut: show the next waiting agent, or fold after the last unless it is pinned.
    private func goToNextWaiting(after answeredId: String, waiting: [String]) {
        guard advancesAfterAnswer else { return }
        // Instant swap; Reduce Motion crossfades.
        let swap = reduceMotion && ThemeStore.shared.resolved.motion != .still ? Animation.easeInOut(duration: 0.2) : nil
        withAnimation(swap) {
            if let next = GlobalShortcutService.nextWaitingAfterAnswer(waiting: waiting, answered: answeredId) {
                sessionStore.selectSession(matchingStableId: next)
            } else if !NotchPanelManager.shared.isPinned {
                NotchPanelManager.shared.collapse()
            }
        }
    }

    @ViewBuilder
    private var waitingFooter: some View {
        let waiting = Self.waitingIds(sessionStore)
        if advancesAfterAnswer, waiting.count >= 2, let index = waiting.firstIndex(of: session.id) {
            Text("\(index + 1) of \(waiting.count) waiting")
                .panelFont(size: 10, weight: .medium) { $0.monospacedDigit() }
                .foregroundColor(TerminalColors.dimmedText)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.bottom, 4 * panelScale)
        }
    }

    private func scrollActivityItem(_ id: String, expanded: Bool, proxy: ScrollViewProxy) {
        Task { @MainActor in
            await Task.yield()
            let anchor: UnitPoint = expanded ? .top : .bottom
            withAnimation(motionOff ? nil : .easeInOut(duration: 0.22)) {
                proxy.scrollTo(id, anchor: anchor)
            }
        }
    }
}

/// The pending request's card, wherever it shows: the session's feed, or a pack's own Fleet home.
struct SessionRequestCard: View {
    let session: SessionData
    let sessionStore: SessionStore
    /// The card's chosen option and the feed row it becomes share this; nil when the option should not morph.
    var answerNamespace: Namespace.ID? = nil
    /// An answer went out; the ids that were waiting before it.
    var onSent: ([String]) -> Void = { _ in }

    var body: some View {
        let questions = session.pendingQuestions
        let sessionKey = session.sessionKey
        let questionProvider = session.provider
        let permissionRisk = session.pendingQuestionResponseContext?.permissionRiskClassification(
            fallbackCwd: session.cwd
        )
        let send: ([Int: Int], [Int: String], String?) -> Bool = { selectedOptionIndexesByQuestion, customAnswersByQuestion, denyReason in
                let waitingBefore = SessionFeedView.waitingIds(sessionStore)
                let sent = sessionStore.answerPendingQuestions(
                    in: sessionKey,
                    selectedOptionIndexesByQuestion: selectedOptionIndexesByQuestion,
                    customAnswersByQuestion: customAnswersByQuestion,
                    denyReason: denyReason
                )
                if sent {
                    if let text = sessionStore.session(for: sessionKey)?.recentAnswers.last?.text {
                        AccessibilityNotification.Announcement(text).post()
                    }
                    onSent(waitingBefore)
                }
                return sent
            }
        let hasContext = session.pendingQuestionResponseContext != nil
        let submitAnswers: (([Int: Int], [Int: String]) -> Bool)? = hasContext ? { send($0, $1, nil) } : nil
        return QuestionPromptView(
            questions: SessionFeedView.headed(questions, by: session.pendingQuestionHelper),
            provider: questionProvider,
            responseHint: ExpandedPanelView.questionResponseHint(for: session),
            permissionRisk: permissionRisk,
            rememberHint: rememberHint(risk: permissionRisk?.risk),
            isPermissionRequest: session.pendingQuestionResponseContext?.kind == .permissionRequest,
            isExpired: session.expiredQuestionRequestId != nil,
            answerLanding: answerNamespace.flatMap { namespace in
                session.pendingQuestionResponseContext.map { ($0.requestId, namespace) }
            },
            onSubmitAnswers: submitAnswers,
            onAnswerInAgent: submitAnswers == nil && questionProvider == .codex
                ? { TerminalJumpService.shared.jump(to: session) }
                : nil,
            onOpenTerminal: { TerminalJumpService.shared.jump(to: session) },
            onDenyWithReason: hasContext ? { send([0: $0], [:], $1) } : nil,
            voiceCard: CardVoice.Card(
                sessionKey: sessionKey,
                requestId: session.pendingQuestionResponseContext?.requestId ?? session.expiredQuestionRequestId
            )
        )
        // A new request is a new card: an armed "press again" must never carry over to another agent's request.
        .id([session.id, session.pendingQuestionResponseContext?.requestId ?? session.expiredQuestionRequestId ?? ""])
    }

    /// "Allowed N times from the notch" for a project-local rule the user keeps allowing; nil for danger or no history.
    private func rememberHint(risk: PermissionRisk?) -> String? {
        guard let context = session.pendingQuestionResponseContext,
              context.kind == .permissionRequest,
              risk != .danger,
              let rule = HookInteractionResponse.rememberedRule(context.permissionSuggestions),
              rule.destination == "localSettings",
              let count = sessionStore.dependencies.approvalLog.standing(
                  rule: rule.key,
                  cwd: context.effectiveCwd(fallback: session.cwd)
              ) else { return nil }
        return String(localized: "Allowed \(count) times from the notch", comment: "Under Don't ask again on an approval card; the argument is how many times the user allowed this rule.")
    }
}

/// Content at its natural height when it fits; a scroll view in the space left when it doesn't.
struct ScrollsWhenTall<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.panelScale) private var panelScale
    @State private var contentHeight: CGFloat?

    var body: some View {
        ScrollView(showsIndicators: false) {
            content
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        // A card cut flat at the edge reads as finished; the fade says there is more.
        .panelScrollFade(scale: panelScale)
        .frame(maxHeight: contentHeight)
    }
}

private struct SessionFeedHeader: View {
    let session: SessionData
    let sessionStore: SessionStore
    @AppStorage(AppSettings.showGitBranchAndPullRequestKey) private var showGitBranchAndPullRequest = true
    @Environment(\.panelScale) private var panelScale
    @State private var isDiffHovered = false
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        VStack(alignment: .leading, spacing: 2 * panelScale) {
            if cardPage != nil {
                cardTitle
            } else {
            HStack(alignment: .firstTextBaseline, spacing: 8 * panelScale) {
                Text(sessionStore.displaySessionLabel(for: session))
                    .panelSessionTitle()
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .accessibilityAddTraits(.isHeader)
                    .layoutPriority(1)
                // A long title keeps its words; the kicker beside it gives up its own, then goes.
                ViewThatFits(in: .horizontal) {
                    kicker(head: kickerHead)
                    kicker(head: session.provider.displayName)
                    Color.clear.frame(width: 0, height: 0)
                }
                Spacer(minLength: 0)
                badges
            }
            }
            if let line = finishedLine {
                Text(line)
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
            }
            if hasDetails { details }
        }
    }

    @ViewBuilder
    private var badges: some View {
        if let contextTokens = session.contextTokens {
            ContextUsageRing(
                usage: ContextUsage(usedTokens: contextTokens, windowTokens: session.contextWindowTokens)
            )
            .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 4 * panelScale }
            .layoutPriority(2)
        }
        if let mode = session.currentModeDisplay {
            ModeBadgeView(mode: mode, rawMode: session.permissionMode)
                .layoutPriority(2)
        }
    }

    private var cardTitle: some View {
        AgentCardTitle(
            mood: PetMood(task: session.task, isProcessing: session.isProcessing),
            mascotSlot: MascotSlot(session.provider), emotion: session.mascotEmotion,
            name: sessionStore.displaySessionLabel(for: session),
            // A cloud session has no terminal.
            openTerminal: session.devinCloudSession == nil ? { TerminalJumpService.shared.jump(to: session) } : nil
        ) {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                Text(verbatim: kickerHead + " · " + elapsed(at: context.date))
            }
        } badges: {
            badges
        }
    }

    private func elapsed(at date: Date) -> String {
        let minutes = max(0, Int(date.timeIntervalSince(session.sessionStartTime) / 60))
        return minutes > 0
            ? Duration.seconds(minutes * 60).formatted(.units(allowed: [.days, .hours, .minutes], width: .narrow, zeroValueUnits: .hide))
            : Duration.seconds(0).formatted(.units(allowed: [.minutes], width: .narrow))
    }

    /// The second line exists only when git or helpers have something to say, or the prompt cache is about to cool.
    private var hasDetails: Bool {
        (showGitBranchAndPullRequest && (session.gitBranch != nil || session.devinCloudSession?.pullRequest != nil))
            || !session.runningHelpers.isEmpty || session.diffSummary != nil || finishedLine != nil
    }

    /// "Finished 14:02 · 6 files · 2 failed" once a turn has ended and the agent is not working again. Files are the ones
    /// touched since the turn began and failures the failed tools still in the feed, both already tracked; a count of zero is left out.
    private var finishedLine: String? {
        guard let ended = session.lastTurnEndedAt, !session.isProcessing,
              session.task == .idle || session.task == .sleeping else { return nil }
        let started = session.lifecycle.turnStartedAt ?? .distantPast
        let files = session.touchedFiles.values.filter { $0 >= started }.count
        let failed = session.recentEvents.filter { $0.status == .error }.count
        var parts = [String(localized: "Finished \(ended.formatted(date: .omitted, time: .shortened))")]
        if files == 1 { parts.append(String(localized: "1 file")) } else if files > 1 { parts.append(String(localized: "\(files) files")) }
        if failed > 0 { parts.append(String(localized: "\(failed) failed")) }
        return parts.joined(separator: " · ")
    }

    /// Provider · project · elapsed, minute by minute.
    private func kicker(head: String) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            PanelKickerLine(head: head, detail: " · " + elapsed(at: context.date))
                .lineLimit(1)
        }
    }

    /// The headline already names the project; a custom session name that doesn't contain it keeps the project in the kicker.
    private var kickerHead: String {
        // A cloud session has no folder; the kicker says where it runs instead.
        if session.devinCloudSession != nil { return DevinCloudSessionInfo.providerName }
        let label = sessionStore.displaySessionLabel(for: session)
        guard !label.localizedCaseInsensitiveContains(session.projectName) else { return session.provider.displayName }
        return [session.provider.displayName, session.projectName].joined(separator: " · ")
    }

    private var details: some View {
        HStack(spacing: 8 * panelScale) {
            if showGitBranchAndPullRequest, let branch = session.gitBranch {
                GitBranchLabel(branch: branch)
                if let pullRequest = session.gitPullRequest {
                    GitPullRequestLabel(pullRequest: pullRequest)
                        .layoutPriority(1)
                }
            } else if showGitBranchAndPullRequest, let pullRequest = session.devinCloudSession?.pullRequest {
                // Without a branch, only a Devin cloud session has one: Devin reports it.
                GitPullRequestLabel(pullRequest: pullRequest)
                    .layoutPriority(1)
            }

            Spacer()

            if !session.runningHelpers.isEmpty {
                let label = ExpandedPanelView.runningHelpersHeaderText(count: session.runningHelpers.count)
                Text(label)
                    .panelFont(size: 10, weight: .medium) { $0.monospacedDigit() }
                    .foregroundColor(NightPalette.glowInk)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityLabel(label)
            }

            if let diffSummary = session.diffSummary {
                Button {
                    let folder = GitBranchReader.worktreeRoot(forRepositoryAt: session.cwd) ?? session.cwd
                    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: folder, isDirectory: true)])
                } label: {
                    Text(diffSummary.shortText)
                        .panelMachineText()
                        .underline(isDiffHovered)
                        .lineLimit(1)
                        .fixedSize()
                        .widenHitArea(h: 4, v: 5)
                }
                .buttonStyle(PressableButtonStyle())
                .onHover { isDiffHovered = $0 }
                .help(diffSummary.badgeText + "\n" + String(localized: "Show repository in Finder"))
                .accessibilityLabel(diffSummary.badgeText)
                .accessibilityHint(String(localized: "Opens the repository folder in Finder"))
            }

            if session.provider == .claude, session.task == .idle, !session.isProcessing {
                TimelineView(.explicit(Guardrails.cacheCoolingTicks(lastActivity: session.lastActivity))) { context in
                    // Only the last minute matters: before that the cache is plainly fine.
                    if let seconds = Guardrails.cacheSecondsLeft(lastActivity: session.lastActivity, now: context.date), seconds < 60 {
                        let mins = seconds / 60
                        let secs = seconds % 60
                        PanelDataText(text: String(localized: "Cache cools in \(mins):\(String(format: "%02d", secs))"), size: 10, weight: .medium)
                            .foregroundColor(TerminalColors.secondaryText)
                            .lineLimit(1)
                            .accessibilityLabel(Text("Prompt cache cools in \(mins) minutes \(secs) seconds"))
                    }
                }
            }
        }
    }
}

/// An agent's header on a card: creature, name over its provider and time, and the way to its terminal.
struct AgentCardTitle<Detail: View, Badges: View>: View {
    let mood: PetMood
    let mascotSlot: MascotSlot?
    var emotion: MascotEmotion.Kind = .neutral
    let name: String
    let openTerminal: (() -> Void)?
    @ViewBuilder let detail: () -> Detail
    @ViewBuilder let badges: () -> Badges
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        HStack(spacing: 9 * panelScale) {
            GlowPet(mood: mood, size: 24 * panelScale, mascotSlot: mascotSlot, emotion: emotion)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .askCardHeadline()
                    .lineLimit(1)
                    .truncationMode(.middle)
                detail()
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.dimmedText)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            badges()
            if let openTerminal {
                HomeCapsule(title: "Terminal", icon: "terminal", action: openTerminal)
                    .fixedSize()
                    .help(String(localized: "Open in terminal"))
                    .accessibilityLabel(String(localized: "Open in terminal"))
            }
        }
    }
}
