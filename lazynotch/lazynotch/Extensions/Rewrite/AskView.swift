import SwiftUI

/// One prompt line for Rewrite and Dispatch: it rewrites the clipboard text, or, in agent mode, starts an agent.
struct AskView: View {
    @Bindable private var store = AskStore.shared
    @Bindable private var dispatch = DispatchStore.shared
    @FocusState private var isInstructionFocused: Bool
    @Environment(\.panelScale) private var panelScale
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = false
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatch = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// A saved request flying from its bubble into the chip row.
    @State private var flight: ChipFlight?
    @Environment(\.cardPage) private var cardPage

    private struct ChipFlight {
        let title: String
        let from: CGRect
        var to: CGRect?
        var landed = false
    }

    private var canDispatch: Bool {
        showDispatch && DispatchBackend.current != nil
    }

    /// With Rewrite off the page is Dispatch alone, so every line is an agent's task.
    private var isAgentLine: Bool {
        canDispatch && (store.isAgentMode || !showRewrite)
    }

    /// A conversation keeps its own scroll view, so on cards it takes the full height.
    private var hasThread: Bool {
        if case .failed = store.phase { return true }
        return !store.turns.isEmpty || store.pendingRequest != nil
    }

    private var hasSide: Bool {
        // Stacked under a full-height conversation the list would nest two scroll views, and classic hides it then too.
        isAgentLine || (showRewrite && store.folder == nil && !ClipboardHistory.shared.entries.isEmpty
            && !(hasThread && ThemeStore.shared.resolved.size.sideWidth == nil))
    }

    @ViewBuilder
    private var page: some View {
        if cardPage != nil {
            VStack(alignment: .leading, spacing: ThemeStore.shared.resolved.material.gap * panelScale) {
                CardSplit(fills: hasThread && !isAgentLine, hasSide: hasSide) {
                    VStack(alignment: .leading, spacing: 8 * panelScale) {
                        masthead
                        composer
                        if showRewrite && !isAgentLine {
                            AskSourceCard(store: store)
                            if store.folder == nil {
                                AskActionChips(store: store, isLastChipFlying: flight != nil, onLastChipFrame: lastChipFrameChanged)
                            }
                            if hasThread {
                                AskThread(store: store, onSaveChip: saveChip)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            }
                        }
                    }
                } side: {
                    if isAgentLine {
                        DispatchControls(part: .choices)
                    } else {
                        AskClipboardHistoryList(store: store, scrolls: hasThread)
                    }
                }
                if isAgentLine { DispatchControls(part: .past) }
            }
            // The card arrangement is rebuilt when the side comes or goes, which drops focus.
            .onChange(of: hasSide) { focusInstruction() }
        } else {
            classicPage
        }
    }

    private var classicPage: some View {
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            masthead
            // The one prompt line sits right under the headline in both modes, so switching Text and Agent never moves it.
            composer
            // Rewrite off (or switched to > agent) hides the clipboard workspace so one task owns the panel.
            if showRewrite && !isAgentLine {
                AskSourceCard(store: store)
                if store.folder == nil {
                    AskActionChips(store: store, isLastChipFlying: flight != nil, onLastChipFrame: lastChipFrameChanged)
                }
                AskResultArea(store: store, onSaveChip: saveChip)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else if isAgentLine {
                ScrollView { DispatchControls(part: .past).padding(.top, 8 * panelScale) }
                    .scrollBounceBehavior(.basedOnSize)
            } else {
                Spacer(minLength: 0)
            }
        }
    }

    var body: some View {
        page
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: isAgentLine)
        .onAppear {
            if showRewrite {
                store.isPageVisible = true
                store.reloadUserChips()
                ClipboardHistory.shared.start()
            }
            focusInstruction()
        }
        .onDisappear {
            store.isPageVisible = false
            dispatch.isLineVisible = false
        }
        .onChange(of: isAgentLine, initial: true) { dispatch.isLineVisible = isAgentLine }
        .coordinateSpace(name: Self.pageSpace)
        .overlay(alignment: .topLeading) { flightGhost }
        .onChange(of: store.focusRequest, focusInstruction)
        .onChange(of: store.instruction) {
            store.commandNote = nil
            store.clearCommandFailure()
            if showRewrite, !isAgentLine { store.absorbPastedSource() }
            if canDispatch { store.switchToAgentModeIfPrefixed() }
        }
    }

    /// The shared prompt line: under the headline in Rewrite and Dispatch alike (the result or the agent's controls follow it).
    private var composer: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            instructionField
            if isAgentLine {
                DispatchControls(part: cardPage == nil ? .all : .action)
                    .padding(.top, 4 * panelScale)
            } else if let note = store.commandNote {
                Text(note)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                CommandHint(text: RewriteCommand.hint(canDispatch: canDispatch))
                    .help(RewriteCommand.usage(canDispatch: canDispatch))
                    .padding(.bottom, 8 * panelScale)
            }
        }
    }

    fileprivate static let pageSpace = "askPage"

    /// The page names what it is doing; the two modes are quiet text options beside it.
    private var masthead: some View {
        HStack(alignment: .lastTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                let title = isAgentLine ? String(localized: "Dispatch an agent")
                    : store.folder == nil ? String(localized: "Rewrite the clipboard") : String(localized: "Ask about a folder")
                if cardPage == nil {
                    PanelHeadline(title)
                } else {
                    Text(title).cardHeadline().fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            // Hidden, not removed, when only one mode exists: the row keeps its height, so the prompt line stays put.
            QuietTabs(
                items: [
                    QuietTabItem(id: false, title: String(localized: "Text")),
                    QuietTabItem(id: true, title: String(localized: "Agent")),
                ],
                selection: Binding(get: { isAgentLine }, set: setAgentMode),
                size: .compact
            )
            .fixedSize()
            .opacity(canDispatch && showRewrite ? 1 : 0)
            .allowsHitTesting(canDispatch && showRewrite)
            .accessibilityHidden(!(canDispatch && showRewrite))
        }
    }

    /// Keeps a typed request as a chip. The flight is skipped when Reduce Motion or Still is on.
    private func saveChip(title: String, instruction: String, from: CGRect) {
        let animates = Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion) != nil
        if animates { flight = ChipFlight(title: title, from: from) }
        guard store.addUserChip(title: title, instruction: instruction) else {
            flight = nil
            return
        }
        focusInstruction()
        guard animates else { return }
        Task { @MainActor in
            // Whatever happens, the real chip is never left hidden.
            try? await Task.sleep(for: .seconds(1))
            flight = nil
        }
    }

    private func lastChipFrameChanged(_ frame: CGRect) {
        guard var current = flight, current.to == nil, frame.width > 0 else { return }
        current.to = frame
        flight = current
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(30))
            withAnimation(Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
                flight?.landed = true
            } completion: { flight = nil }
        }
    }

    @ViewBuilder
    private var flightGhost: some View {
        if let flight, let to = flight.to {
            let rect = flight.landed ? to : flight.from
            Text(flight.title)
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // Deferred a turn, as focus set while the page is still being inserted doesn't stick.
    private func focusInstruction() {
        Task { @MainActor in
            isInstructionFocused = true
        }
    }

    private var placeholder: String {
        if isAgentLine { return String(localized: "What should the new agent do?") }
        if store.folder != nil { return String(localized: "What do you want to know?") }
        return store.turns.isEmpty ? String(localized: "Ask, or say how to change the text…") : String(localized: "Ask a follow-up or ask for changes…")
    }

    private var instructionField: some View {
        // One field whose text is Rewrite's instruction or Dispatch's task, so switching keeps focus and the caret.
        let text = isAgentLine ? $dispatch.task : $store.instruction
        let onCard = cardPage != nil
        // On a card the task gets a roomy box.
        let isRoomy = onCard && isAgentLine
        return HStack(alignment: .firstTextBaseline, spacing: 6 * panelScale) {
            if isRoomy {
                EmptyView()
            } else if isAgentLine {
                agentToken
            } else {
                Image(systemName: "sparkles")
                    .panelIcon(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.dimmedText)
            }

            TextField("", text: text, axis: .vertical)
                // Wraps and grows with the instruction instead of scrolling sideways out of sight.
                .lineLimit(1...6)
                .textFieldStyle(.plain)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .tint(NightPalette.glowInk)
                // Drawn here rather than as the field's prompt, which AppKit paints in its own grey.
                .overlay(alignment: .topLeading) {
                    if text.wrappedValue.isEmpty {
                        Text(placeholder)
                            .panelFont(size: 12)
                            .foregroundColor(TerminalColors.dimmedText)
                            .lineLimit(onCard ? 3 : 1)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityLabel(placeholder)
                .focused($isInstructionFocused)
                .onSubmit(isAgentLine ? dispatch.send : store.runCustom)

        }
        .padding(.horizontal, (onCard ? 12 : 8) * panelScale)
        .padding(.vertical, (onCard ? 10 : 6) * panelScale)
        .modifier(PromptWell(onCard: onCard, isRoomy: isRoomy) { isInstructionFocused = true })
    }

    /// `> agent` in the alive ink, leading the line in agent mode. Plain text: the Rewrite/Dispatch switch is the one control.
    private var agentToken: some View {
        Text(verbatim: "> agent")
            .panelFont(size: 12, weight: .medium)
            .foregroundColor(NightPalette.glowInk)
    }

    private func setAgentMode(_ on: Bool) {
        store.isAgentMode = on
        focusInstruction()
    }
}

private struct PromptWell: ViewModifier {
    let onCard: Bool
    let isRoomy: Bool
    let focus: () -> Void
    @Environment(\.panelScale) private var panelScale

    func body(content: Content) -> some View {
        if onCard {
            content
                .frame(maxWidth: .infinity, minHeight: isRoomy ? (ThemeStore.shared.resolved.size.sideWidth == nil ? 56 : 92) * panelScale : nil, alignment: .topLeading)
                .contentShape(Rectangle())
                .onTapGesture(perform: focus)
                .cardSink(radius: 12 * panelScale)
        } else {
            content
                .background(RoundedRectangle(cornerRadius: themedRadius(6 * panelScale), style: .continuous).fill(NightPalette.well))
                // The well reaches 8pt past the text edge, so the text still lands on the page's grid line.
                .padding(.horizontal, -8 * panelScale)
        }
    }
}

// MARK: - Source

private struct AskSourceCard: View {
    @Environment(\.panelScale) private var panelScale

    let store: AskStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var sourceDetail: String {
        let count = store.sourceText.count
        if store.sourceFullLength > count {
            return " · " + String(localized: "\(count.formatted()) of \(store.sourceFullLength.formatted()) characters")
        }
        return " · " + String(AttributedString(localized: "^[\(count) character](inflect: true)").characters)
    }

    private var editChips: some View {
        PanelTextAction(title: "Edit chips…", role: .quiet, size: .small, action: store.editUserChips)
            .help(String(localized: "Add your own chips in rewrite-actions.json"))
    }

    var body: some View {
        if let folder = store.folder {
            HStack(spacing: 6 * panelScale) {
                Image(systemName: "folder")
                    .panelIcon(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .accessibilityHidden(true)
                Text(folder.lastPathComponent)
                    .panelFont(size: 12, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(SetupState.abbreviatingHome(folder))
                Text("Read only")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
                    .fixedSize()
                    .help(String(localized: "Claude can read and search this folder. It can't change files, run commands or use the internet."))
                Spacer(minLength: 0)
                PanelTextAction(title: "Clear", role: .quiet, size: .small) { store.setFolder(nil) }
                    .help(String(localized: "Back to text"))
            }
            .padding(.bottom, 4 * panelScale)
        } else if store.sourceText.isEmpty {
            AskFolderButton(store: store)
            HStack(spacing: 12 * panelScale) {
                PanelTextAction(title: "Paste clipboard", icon: "doc.on.clipboard", role: .alive, action: store.loadClipboard)
                Text("to use the chips")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
                Spacer(minLength: 0)
                editChips
            }
        } else {
            VStack(alignment: .leading, spacing: 4 * panelScale) {
                HStack(spacing: 12 * panelScale) {
                    PanelKickerLine(head: String(localized: "Source"), detail: sourceDetail)
                    Spacer(minLength: 0)
                    PanelTextAction(title: "Clear", role: .quiet, size: .small, action: store.clearSource)
                        .help(String(localized: "Clear source"))
                    editChips
                }

                ScrollView {
                    Text(store.sourceText)
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.secondaryText)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                // Shrinks once there's a result, which needs the room more.
                .frame(maxHeight: store.phase == .idle ? 160 : 70)
                .fixedSize(horizontal: false, vertical: true)
                .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: store.phase == .idle)
            }
            .padding(.bottom, 4 * panelScale)
        }
    }
}

/// Opens the list of folders to ask about: where agents are, then recent ones.
private struct AskFolderButton: View {
    let store: AskStore
    @State private var isOpen = false

    var body: some View {
        PanelTextAction(title: "Ask about a folder…", icon: "folder", role: .quiet) { isOpen.toggle() }
            .popover(isPresented: $isOpen, arrowEdge: .bottom) {
                Extensions.folderList { url in
                    isOpen = false
                    if let url { store.setFolder(url) }
                }
            }
    }
}

// MARK: - Actions

private struct AskActionChips: View {
    @Environment(\.panelScale) private var panelScale
    let store: AskStore
    /// A chip is on its way in from a saved request, so the real one waits for it.
    let isLastChipFlying: Bool
    let onLastChipFrame: (CGRect) -> Void

    var body: some View {
        let isEnabled = !store.sourceText.isEmpty || store.result != nil
        AskFlowLayout(spacing: 12 * panelScale) {
            Group {
                ForEach(AskAction.allCases) { action in
                    AskChip(title: action.title) { store.run(action: action) }
                }
                // Offsets as ids, since the user's titles can repeat.
                ForEach(Array(store.userChips.enumerated()), id: \.offset) { index, chip in
                    let isLast = index == store.userChips.count - 1
                    AskChip(title: chip.title) { store.run(chip: chip) }
                        .opacity(isLast && isLastChipFlying ? 0 : 1)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(AskView.pageSpace)) } action: { frame in
                            if isLast { onLastChipFrame(frame) }
                        }
                }
            }
            .disabled(!isEnabled)
        }
        if store.userChipsUnreadable {
            Text("rewrite-actions.json couldn't be read")
                .panelFont(size: 12, design: .monospaced)
                .foregroundColor(TerminalColors.red)
        }
    }
}

/// A rewrite action as quiet text; the title is the user's own words for saved chips, so it is shown as written.
private func AskChip(title: String, action: @escaping () -> Void) -> some View {
    PanelTextAction(title: LocalizedStringKey("\(RewriteChip.clipped(title))"), role: .quiet, size: .small, action: action)
}

/// Lays chips out left to right, wrapping onto a new row when the next one doesn't fit.
private struct AskFlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, maxWidth: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = arrange(subviews, maxWidth: bounds.width).frames
        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func arrange(_ subviews: Subviews, maxWidth: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var origin = CGPoint.zero
        var rowHeight: CGFloat = 0
        var width: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if origin.x > 0, origin.x + size.width > maxWidth {
                origin.x = 0
                origin.y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: origin, size: size))
            width = max(width, origin.x + size.width)
            origin.x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (frames, CGSize(width: width, height: origin.y + rowHeight))
    }
}

// MARK: - Clipboard history

private struct AskClipboardHistoryList: View {
    @Environment(\.panelScale) private var panelScale
    let store: AskStore
    /// False on a card as tall as its content: the page does the scrolling.
    var scrolls = true
    private let history = ClipboardHistory.shared
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        if !history.entries.isEmpty {
            VStack(alignment: .leading, spacing: 4 * panelScale) {
                let shortcuts = "⌘1–\(min(history.entries.count, 9))"
                if cardPage == nil {
                    PanelKickerLine(head: String(localized: "Recent clipboard"), detail: history.entries.count == 1 ? nil : " · " + shortcuts)
                } else {
                    Text("Recent clipboard")
                        .panelFont(size: 13, weight: .semibold)
                        .foregroundColor(ThemeStore.shared.resolved.palette.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
                if scrolls {
                    ScrollView { rows }
                        .scrollIndicators(.automatic)
                        // The hover pills reach past the page inset; each row's text stays on it.
                        .padding(.horizontal, -10 * panelScale)
                } else {
                    rows.padding(.horizontal, -10 * panelScale)
                }
            }
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 2 * panelScale) {
            ForEach(Array(history.entries.enumerated()), id: \.offset) { index, entry in
                AskHistoryRow(number: index + 1, text: entry) { store.setSource(entry) }
            }
        }
    }
}

private struct AskHistoryRow: View {
    @Environment(\.panelScale) private var panelScale
    let number: Int
    let text: String
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 8 * panelScale) {
                KeyCap(text: "⌘\(number)")
                // Two lines per entry, so a multi-line copy doesn't take over the list.
                Text(String(text.prefix(400)).replacingOccurrences(of: "\n", with: " "))
                    .panelFont(size: 11)
                    .foregroundColor(isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(2)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10 * panelScale)
            .padding(.vertical, 5 * panelScale)
            .background(RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous).fill(isHovered ? (cardPage == nil ? NightPalette.well : cardLift) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(String(localized: "Clipboard \(number): \(String(text.prefix(80)))"))
        .accessibilityHint(String(localized: "Loads it as the source"))
    }
}

// MARK: - Result

private struct AskResultArea: View {
    let store: AskStore
    let onSaveChip: (String, String, CGRect) -> Void

    var body: some View {
        if store.turns.isEmpty, store.pendingRequest == nil, !isFailed {
            if store.folder == nil { AskClipboardHistoryList(store: store) }
        } else {
            AskThread(store: store, onSaveChip: onSaveChip)
        }
    }

    private var isFailed: Bool {
        if case .failed = store.phase { return true }
        return false
    }
}

private struct AskThread: View {
    @Environment(\.panelScale) private var panelScale
    private static let bottomID = "bottom"

    let store: AskStore
    let onSaveChip: (String, String, CGRect) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The Changes pill is on; holding Option shows the same view for as long as it is held.
    @State private var isChangesPinned = false
    @State private var isOptionHeld = false
    @State private var optionMonitor: Any?
    @State private var changes: [WordDiff.Segment]?

    private var showsChanges: Bool { isChangesPinned || isOptionHeld }

    /// What the latest reply is compared with: the source for the first reply, the reply before it after that.
    private var comparisonBase: String? {
        guard store.folder == nil, let last = store.turns.indices.last else { return nil }
        let base = last == 0 ? store.sourceText : store.turns[last - 1].reply
        return base.isEmpty || base == store.turns[last].reply ? nil : base
    }

    var body: some View {
        let motion = Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
        let insertTransition: AnyTransition = motion != nil ? .opacity.combined(with: .offset(y: 6)) : .opacity

        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10 * panelScale) {
                    ForEach(Array(store.turns.enumerated()), id: \.offset) { index, turn in
                        let isLatest = index == store.turns.count - 1 && store.pendingRequest == nil
                        AskRequestBubble(text: turn.request, onSave: turn.isTyped ? { name, frame in
                            onSaveChip(name, turn.request, frame)
                        } : nil)
                        AskReplyCard(text: turn.reply, changes: isLatest && showsChanges ? changes : nil, isDone: isLatest)
                            .transition(insertTransition)
                        if isLatest {
                            latestReplyActions
                        }
                    }
                    if let pending = store.pendingRequest {
                        AskRequestBubble(text: pending)
                            .transition(insertTransition)
                        if !store.partialReply.isEmpty {
                            AskReplyCard(text: store.partialReply, changes: nil, isDone: false)
                        }
                        runningRow
                            .transition(insertTransition)
                    }
                    if case .failed(let message) = store.phase {
                        if let failed = store.failedRequestText {
                            AskRequestBubble(text: failed)
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 4 * panelScale) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .panelIcon(size: 10, weight: .semibold)
                                .accessibilityHidden(true)
                            if store.isClaudeFailure, store.setupFailure == nil {
                                Text("Claude couldn't finish this. Try again, or check Claude Code in a terminal.")
                            } else {
                                Text(verbatim: message)
                            }
                        }
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if store.isClaudeFailure, store.setupFailure == nil {
                            Text(verbatim: message)
                                .panelMachineText()
                                .foregroundColor(TerminalColors.secondaryText)
                                .lineLimit(3)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if store.canRetry {
                            PanelTextAction(title: "Try again", action: store.retry)
                        }
                    }
                    Color.clear.frame(height: 1).id(Self.bottomID)
                }
                .padding(.vertical, 2 * panelScale)
                .animation(motion, value: store.turns.count)
                .animation(motion, value: store.pendingRequest)
            }
            .scrollIndicators(.automatic)
            .onAppear {
                proxy.scrollTo(Self.bottomID, anchor: .bottom)
                optionMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { event in
                    isOptionHeld = event.modifierFlags.contains(.option)
                    return event
                }
            }
            .onDisappear {
                if let optionMonitor { NSEvent.removeMonitor(optionMonitor) }
                optionMonitor = nil
                isOptionHeld = false
            }
            .onChange(of: showsChanges) { _, shows in if shows { loadChanges() } }
            .onChange(of: store.turns.count) {
                isChangesPinned = false
                changes = nil
                scrollToBottom(proxy)
            }
            .onChange(of: store.pendingRequest) { scrollToBottom(proxy) }
            // Per chunk, so no animation: a spring per token would chase the text.
            .onChange(of: store.partialReply) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
        }
    }

    private func loadChanges() {
        guard changes == nil, let base = comparisonBase, let reply = store.result else { return }
        Task {
            let segments = await Task.detached { WordDiff.segments(from: base, to: reply) }.value
            if showsChanges { withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) { changes = segments } }
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
    }

    private var runningRow: some View {
        HStack(spacing: 8 * panelScale) {
            // Once the reply is filling in, its card carries the running bullet instead.
            if store.partialReply.isEmpty {
                ProcessingSpinner().accessibilityHidden(true)
                Text("Asking Claude…")
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
            }
            Spacer(minLength: 0)
            PanelTextAction(title: "Cancel", action: store.cancel)
        }
    }

    private var latestReplyActions: some View {
        HStack(spacing: 12 * panelScale) {
            // Both titles are laid out, so the slot keeps the width of the wider one.
            ZStack(alignment: .leading) {
                PanelTextAction(title: "Copied", action: {}).hidden().accessibilityHidden(true)
                PanelTextAction(title: store.isShowingCopied ? "Copied" : "Copy", trailing: {
                    if AppSettings.showKeysOnRequestCards() { KeyCap(text: "⇧⌘C") }
                }, action: store.copyResult)
            }
            if comparisonBase != nil {
                PanelTextAction(title: "Changes", role: showsChanges ? .normal : .quiet) { isChangesPinned.toggle() }
                .accessibilityAddTraits(showsChanges ? .isSelected : [])
                .help(String(localized: "Show what changed (or hold Option)"))
            }
            Spacer(minLength: 0)
            PanelTextAction(title: "New chat", action: store.newChat)
        }
    }
}

/// What the user asked, right-aligned so the chat reads as a conversation.
/// A request the user typed offers "Save as chip" on hover: name it in place and it joins the chip row.
private struct AskRequestBubble: View {
    @Environment(\.panelScale) private var panelScale
    let text: String
    /// Given the chip's name and the bubble's frame; nil when the request can't be kept.
    var onSave: ((String, CGRect) -> Void)?
    @State private var isHovered = false
    @State private var isNaming = false
    @State private var name = ""
    @State private var frame = CGRect.zero
    @FocusState private var isNameFocused: Bool
    @FocusState private var isBubbleFocused: Bool
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        VStack(alignment: .trailing, spacing: 4 * panelScale) {
            HStack {
                Spacer(minLength: (onSave == nil ? 40 : 90) * panelScale)
                Text(text)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .textSelection(.enabled)
                    .multilineTextAlignment(.trailing)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(AskView.pageSpace)) } action: { frame = $0 }
                    .focusable(onSave != nil)
                    .focused($isBubbleFocused)
                    .contextMenu {
                        if onSave != nil { Button(String(localized: "Save as chip"), action: beginNaming) }
                    }
                    .overlay(alignment: .leading) {
                        if onSave != nil, isHovered || isBubbleFocused, !isNaming {
                            PanelTextAction(title: "Save as chip", role: .quiet, size: .small, action: beginNaming)
                                .alignmentGuide(.leading) { $0[.trailing] + 6 * panelScale }
                        }
                    }
            }
            if isNaming {
                TextField("", text: $name, prompt: Text("Name this chip").foregroundColor(TerminalColors.dimmedText))
                    .textFieldStyle(.plain)
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.primaryText)
                    .focused($isNameFocused)
                    .onSubmit(commit)
                    .onExitCommand { isNaming = false }
                    .padding(.horizontal, 6 * panelScale)
                    .frame(width: 150 * panelScale, height: 24 * panelScale)
                    .background(RoundedRectangle(cornerRadius: themedRadius(6 * panelScale), style: .continuous).fill(cardPage == nil ? NightPalette.well : cardLift))
            }
        }
        .onHover { isHovered = $0 }
        .accessibilityAction(named: Text("Save as chip")) { if onSave != nil { beginNaming() } }
    }

    private func beginNaming() {
        name = ""
        isNaming = true
        isNameFocused = true
    }

    private func commit() {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        isNaming = false
        guard !title.isEmpty else { return }
        onSave?(title, frame)
    }
}

private struct AskReplyCard: View {
    @Environment(\.panelScale) private var panelScale
    let text: String
    /// Word-level comparison with the text it came from; nil shows the reply as it is.
    let changes: [WordDiff.Segment]?
    /// False while the reply is still arriving.
    let isDone: Bool

    var body: some View {
        content
            .panelFont(size: 13)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, 12 * panelScale)
            .padding(.top, 8 * panelScale)
            .overlay(alignment: .topTrailing) { marker.padding(.top, 12 * panelScale).accessibilityHidden(true) }
    }

    @ViewBuilder
    private var content: some View {
        if let changes {
            changes.reduce(Text(verbatim: "")) { result, segment in
                switch segment.kind {
                case .same: result + Text(segment.text).foregroundColor(TerminalColors.secondaryText)
                case .removed: result + Text(segment.text).strikethrough().foregroundColor(TerminalColors.dimmedText)
                case .added: result + Text(segment.text).fontWeight(.medium).foregroundColor(TerminalColors.primaryText)
                }
            }
            .accessibilityLabel(Text(WordDiff.spoken(changes)))
        } else {
            Text(text).foregroundColor(TerminalColors.primaryText)
        }
    }

    /// A lime bullet while the reply arrives, then a slate tick.
    @ViewBuilder
    private var marker: some View {
        if isDone {
            Image(systemName: "checkmark").panelIcon(size: 8, weight: .bold).foregroundColor(NightPalette.slate)
        } else {
            Circle().fill(NightPalette.glowInk).frame(width: 5 * panelScale, height: 5 * panelScale)
        }
    }
}

/// Commands are typed as written, so they read as machine text. One line: the last command drops before any wraps.
private struct CommandHint: View {
    let text: String

    var body: some View {
        let commands = text.components(separatedBy: "  ·  ")
        ViewThatFits(in: .horizontal) {
            ForEach((1...commands.count).reversed(), id: \.self) { count in
                line(commands.prefix(count).joined(separator: "  ·  "))
            }
        }
    }

    private func line(_ string: String) -> some View {
        Text(string)
            .panelMachineText()
            .lineLimit(1)
    }
}
