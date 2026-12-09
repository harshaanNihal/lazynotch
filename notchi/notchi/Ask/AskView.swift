import SwiftUI

/// One prompt line for Rewrite and Dispatch: it rewrites the clipboard text, or, in agent mode, starts an agent.
struct AskView: View {
    @Bindable private var store = AskStore.shared
    @Bindable private var dispatch = DispatchStore.shared
    @FocusState private var isInstructionFocused: Bool
    @Environment(\.panelScale) private var panelScale
    @AppStorage(AppSettings.showRewriteSectionKey) private var showRewrite = true
    @AppStorage(AppSettings.showDispatchSectionKey) private var showDispatch = true

    private var canDispatch: Bool {
        showDispatch && (HerdrService.isAvailable || TmuxService.shared.isAvailable)
    }

    /// With Rewrite off the page is Dispatch alone, so every line is an agent's task.
    private var isAgentLine: Bool {
        canDispatch && (store.isAgentMode || !showRewrite)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            // Rewrite off means the app never reads the clipboard, so none of its parts show.
            if showRewrite {
                AskSourceCard(store: store)
                AskActionChips(store: store)
                AskResultArea(store: store)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                Spacer(minLength: 0)
            }
            // At the bottom, like a chat, so a follow-up goes right under the reply it changes.
            VStack(alignment: .leading, spacing: 3 * panelScale) {
                instructionField
                if isAgentLine {
                    DispatchControls()
                        .padding(.top, 3 * panelScale)
                    Text(HerdrService.isAvailable
                        ? String(localized: "Opens a Herdr tab in the folder, starts Claude under the profile, and sends the task.")
                        : String(localized: "Opens a tmux window in the folder, starts Claude under the profile, and sends the task."))
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                        .padding(.horizontal, 8 * panelScale)
                } else {
                    Text(store.commandNote ?? (canDispatch
                        ? String(localized: "> agent <task>  ·  > task <text>  ·  > focus <minutes>  ·  > open <url>")
                        : String(localized: "> task <text>  ·  > focus <minutes>  ·  > open <url>")))
                        .panelFont(size: 10)
                        .foregroundColor(store.commandNote == nil ? TerminalColors.dimmedText : TerminalColors.secondaryText)
                        .lineLimit(1)
                        .padding(.horizontal, 8 * panelScale)
                }
            }
        }
        .onAppear {
            if showRewrite {
                store.isPageVisible = true
                store.reloadUserChips()
                ClipboardHistory.shared.start()
            }
            focusInstruction()
        }
        .onDisappear { store.isPageVisible = false }
        .onChange(of: store.focusRequest, focusInstruction)
        .onChange(of: store.instruction) {
            store.commandNote = nil
            if canDispatch { store.switchToAgentModeIfPrefixed() }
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
        return store.turns.isEmpty ? String(localized: "Ask, or say how to change the text…") : String(localized: "Ask a follow-up or ask for changes…")
    }

    private var instructionField: some View {
        // One field whose text is Rewrite's instruction or Dispatch's task, so switching keeps focus and the caret.
        let text = isAgentLine ? $dispatch.task : $store.instruction
        return HStack(alignment: .firstTextBaseline, spacing: 6 * panelScale) {
            if isAgentLine {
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
                            .lineLimit(1)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityLabel(placeholder)
                .focused($isInstructionFocused)
                .onSubmit(isAgentLine ? dispatch.send : store.runCustom)

            if canDispatch, showRewrite, !isAgentLine {
                AskChip(title: String(localized: "Agent")) { setAgentMode(true) }
                    .help(String(localized: "Start an agent with this line instead (or type > agent)"))
            }
        }
        .padding(.horizontal, 8 * panelScale)
        .padding(.vertical, 6 * panelScale)
        .background(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous).fill(TerminalColors.subtleBackground))
    }

    /// `> agent` in the alive ink, leading the line in agent mode; clicking it goes back to Rewrite.
    @ViewBuilder
    private var agentToken: some View {
        let token = Text(verbatim: "> agent")
            .panelFont(size: 12, weight: .medium)
            .foregroundColor(NightPalette.glowInk)
        if showRewrite {
            Button { setAgentMode(false) } label: { token.contentShape(Rectangle()) }
                .buttonStyle(PressableButtonStyle())
                .help(String(localized: "Back to Rewrite"))
        } else {
            token
        }
    }

    private func setAgentMode(_ on: Bool) {
        store.isAgentMode = on
        focusInstruction()
    }
}

// MARK: - Source

private struct AskSourceCard: View {
    @Environment(\.panelScale) private var panelScale
    // Shows the whole source in practice while never laying out an unbounded string.
    private static let previewLength = 20_000

    let store: AskStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if store.sourceText.isEmpty {
            PanelPillButton(title: "Paste clipboard", systemImage: "doc.on.clipboard", action: store.loadClipboard)
        } else {
            VStack(alignment: .leading, spacing: 4 * panelScale) {
                HStack(spacing: 6 * panelScale) {
                    Text("Source")
                        .panelFont(size: 11, weight: .semibold)
                        .foregroundColor(TerminalColors.secondaryText)
                    Text("^[\(store.sourceText.count) character](inflect: true)")
                        .panelFont(size: 10, transform: { $0.monospacedDigit() })
                        .foregroundColor(TerminalColors.dimmedText)
                    Spacer(minLength: 0)
                    Button(action: store.clearSource) {
                        Image(systemName: "xmark")
                            .panelIcon(size: 9, weight: .bold)
                            .foregroundColor(TerminalColors.dimmedText)
                            .frame(width: 16 * panelScale, height: 16 * panelScale)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .help(String(localized: "Clear source"))
                    .accessibilityLabel(String(localized: "Clear source"))
                }

                ScrollView {
                    Text(String(store.sourceText.prefix(Self.previewLength)))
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
            .padding(8 * panelScale)
            .background(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous).fill(TerminalColors.subtleBackground))
        }
    }
}

// MARK: - Actions

private struct AskActionChips: View {
    @Environment(\.panelScale) private var panelScale
    let store: AskStore

    var body: some View {
        let isEnabled = !store.sourceText.isEmpty || store.result != nil
        AskFlowLayout(spacing: 5 * panelScale) {
            Group {
                ForEach(AskAction.allCases) { action in
                    AskChip(title: action.title) { store.run(action: action) }
                }
                // Offsets as ids, since the user's titles can repeat.
                ForEach(Array(store.userChips.enumerated()), id: \.offset) { _, chip in
                    AskChip(title: chip.title) { store.run(chip: chip) }
                }
            }
            .disabled(!isEnabled)

            AskChip(title: String(localized: "Edit chips…"), action: store.editUserChips)
                .help(String(localized: "Add your own chips in rewrite-actions.json"))
        }
        if !isEnabled {
            Text("Paste or pick some text first.")
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.secondaryText)
        }
        if store.userChipsUnreadable {
            Text("rewrite-actions.json couldn't be read")
                .panelFont(size: 10)
                .foregroundColor(TerminalColors.secondaryText)
        }
    }
}

private struct AskChip: View {
    let title: String
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Text(title)
                .panelFont(size: 11, weight: .medium)
                // Disabled keeps its well and drops to Dusk Slate Text: one dim, still readable.
                .foregroundColor(!isEnabled ? TerminalColors.dimmedText : isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                .lineLimit(1)
                .padding(.horizontal, 7 * panelScale)
                .frame(height: 22 * panelScale)
                .background(
                    RoundedRectangle(cornerRadius: themedRadius(5), style: .continuous)
                        .fill(isHovered && isEnabled ? TerminalColors.hoverBackground : TerminalColors.subtleBackground)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
    }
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
    private let history = ClipboardHistory.shared

    var body: some View {
        if !history.entries.isEmpty {
            VStack(alignment: .leading, spacing: 3 * panelScale) {
                Text("Recent clipboard")
                    .panelFont(size: 11, weight: .semibold)
                    .foregroundColor(TerminalColors.secondaryText)
                    .padding(.horizontal, 4 * panelScale)
                ScrollView {
                    VStack(alignment: .leading, spacing: 1 * panelScale) {
                        ForEach(Array(history.entries.enumerated()), id: \.offset) { index, entry in
                            AskHistoryRow(number: index + 1, text: entry) { store.setSource(entry) }
                        }
                    }
                }
                .scrollIndicators(.automatic)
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

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: 8 * panelScale) {
                Text(verbatim: "⌘\(number)")
                    .panelFont(size: 10, transform: { $0.monospacedDigit() })
                    .foregroundColor(TerminalColors.dimmedText)
                // Two lines per entry, so a multi-line copy doesn't take over the list.
                Text(String(text.prefix(400)).replacingOccurrences(of: "\n", with: " "))
                    .panelFont(size: 11)
                    .foregroundColor(isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(2)
                    .truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4 * panelScale)
            .padding(.vertical, 2 * panelScale)
            .background(RoundedRectangle(cornerRadius: themedRadius(5), style: .continuous).fill(isHovered ? TerminalColors.hoverBackground : .clear))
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

    var body: some View {
        if store.turns.isEmpty, store.pendingRequest == nil, !isFailed {
            AskClipboardHistoryList(store: store)
        } else {
            AskThread(store: store)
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
    private static let insertTransition: AnyTransition = .opacity.combined(with: .offset(y: 6))

    let store: AskStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let motion = Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)

        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10 * panelScale) {
                    ForEach(Array(store.turns.enumerated()), id: \.offset) { index, turn in
                        AskRequestBubble(text: turn.request)
                        AskReplyCard(text: turn.reply)
                            .transition(Self.insertTransition)
                        if index == store.turns.count - 1, store.pendingRequest == nil {
                            latestReplyActions
                        }
                    }
                    if let pending = store.pendingRequest {
                        AskRequestBubble(text: pending)
                            .transition(Self.insertTransition)
                        runningRow
                            .transition(Self.insertTransition)
                    }
                    if case .failed(let message) = store.phase {
                        if let failed = store.failedRequestText {
                            AskRequestBubble(text: failed)
                        }
                        HStack(alignment: .firstTextBaseline, spacing: 4 * panelScale) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .panelIcon(size: 10, weight: .semibold)
                                .accessibilityHidden(true)
                            Text(message)
                                .textSelection(.enabled)
                        }
                        .panelFont(size: 12)
                        .foregroundColor(TerminalColors.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if store.failedRequestText != nil {
                            PanelPillButton(title: "Try again", systemImage: "arrow.clockwise", action: store.retry)
                        }
                    }
                    Color.clear.frame(height: 1).id(Self.bottomID)
                }
                .padding(.vertical, 2 * panelScale)
                .animation(motion, value: store.turns.count)
                .animation(motion, value: store.pendingRequest)
            }
            .scrollIndicators(.automatic)
            .onAppear { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
            .onChange(of: store.turns.count) { scrollToBottom(proxy) }
            .onChange(of: store.pendingRequest) { scrollToBottom(proxy) }
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) { proxy.scrollTo(Self.bottomID, anchor: .bottom) }
    }

    private var runningRow: some View {
        HStack(spacing: 8 * panelScale) {
            ProcessingSpinner().accessibilityHidden(true)
            Text("Asking Claude…")
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)
            Spacer(minLength: 0)
            PanelPillButton(title: "Cancel", systemImage: "xmark", action: store.cancel)
        }
        .padding(.horizontal, 4 * panelScale)
    }

    private var latestReplyActions: some View {
        HStack(spacing: 8 * panelScale) {
            PanelPillButton(
                title: store.isShowingCopied ? "Copied" : "Copy",
                systemImage: store.isShowingCopied ? "checkmark" : "doc.on.doc",
                action: store.copyResult
            )
            Spacer(minLength: 0)
            PanelPillButton(title: "New chat", systemImage: "plus.bubble", action: store.newChat)
        }
    }
}

/// What the user asked, right-aligned so the chat reads as a conversation.
private struct AskRequestBubble: View {
    @Environment(\.panelScale) private var panelScale
    let text: String

    var body: some View {
        HStack {
            Spacer(minLength: 40)
            Text(text)
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.secondaryText)
                .textSelection(.enabled)
                .padding(.horizontal, 8 * panelScale)
                .padding(.vertical, 5 * panelScale)
                .background(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous).fill(TerminalColors.hoverBackground))
        }
    }
}

private struct AskReplyCard: View {
    @Environment(\.panelScale) private var panelScale
    let text: String

    var body: some View {
        Text(text)
            .panelFont(size: 12)
            .foregroundColor(TerminalColors.primaryText)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8 * panelScale)
            .background(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous).fill(TerminalColors.subtleBackground))
    }
}
