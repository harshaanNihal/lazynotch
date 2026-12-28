import AppKit
import SwiftUI

struct PlannerNotesView: View {
    @Bindable private var notes = PlannerNotes.shared
    private let store = PlannerStore.shared
    @State private var failedHint: String?
    @Bindable private var dispatch = DispatchStore.shared
    /// The agent just started from a line here, so its launch line shows under the Notes.
    @State private var sentFromNotes = false
    @State private var ticks: [NotesTaskTick] = []
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cardPage) private var cardPage

    /// On two-column cards the word count and key hints have their own card.
    private var hasSide: Bool { cardPage != nil && ThemeStore.shared.resolved.size.sideWidth != nil }

    /// The card bleeds this far past the page inset, so it keeps its wide footprint while its text stays on the page's left edge.
    private var cardBleed: CGFloat { 10 * panelScale }

    /// The text view already indents its text by `NotesTextView.lineFragmentPadding`; this makes up the rest of the card's inset.
    private var notesTextInset: CGFloat {
        max(0, cardBleed - NotesTextView.lineFragmentPadding)
    }

    var body: some View {
        let linked = PlannerNotes.linkedLines(in: notes.text, links: notes.taskLinks)
        let resolved = ThemeStore.shared.resolved
        Group {
            if cardPage == nil {
                VStack(spacing: 10 * panelScale) {
                    DayMasthead { PanelHeadline(String(localized: "Notes")) }
                    notesCard(linked: linked, resolved: resolved)
                }
            } else {
                CardSplit(fills: true, hasSide: hasSide) {
                    VStack(spacing: 10 * panelScale) {
                        DayCardHead(title: String(localized: "Notes"))
                        notesCard(linked: linked, resolved: resolved)
                        if !hasSide {
                            wordCount.panelFont(size: 10).foregroundColor(TerminalColors.secondaryText)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, cardBleed)
                        }
                    }
                } side: {
                    VStack(alignment: .leading, spacing: 8 * panelScale) {
                        wordCount.panelFont(size: 13, weight: .semibold).foregroundColor(TerminalColors.primaryText)
                            .accessibilityAddTraits(.isHeader)
                        if notes.isEditable, let hint = availableHint(separator: "\n") {
                            notesHint(hint)
                                .lineSpacing(4 * panelScale)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .onChange(of: notes.text) { _, _ in
                failedHint = nil
                if !dispatch.isSending { sentFromNotes = false }
            }
            .onChange(of: linked.map(\.reminderId), initial: true) { _, ids in store.watchLinkedReminders(Set(ids)) }
            .onDisappear(perform: notes.saveNow)
    }

    private func notesCard(linked: [PlannerNotes.LinkedLine], resolved: ResolvedTheme) -> some View {
        VStack(spacing: 0) {
            NotesTextView(
                text: $notes.text,
                linkedLines: linked,
                doneIds: Set(store.linkedCompletion.filter(\.value).keys),
                font: resolved.typography.nsFont(size: 13 * PanelTypography.fontScale(panelScale: panelScale)),
                textColor: NSColor(TerminalColors.primaryText),
                linkColor: NSColor(TerminalColors.secondaryText),
                isLightAppearance: ChartPalette.isLight(resolved.palette),
                isEditable: notes.isEditable,
                accessibilityLabel: String(localized: "Notes"),
                onCommandReturn: convertLineToTask,
                onSendLine: sendLineToAgent,
                onOpenReminder: store.openReminder,
                onTicks: { ticks = $0 }
            )
                .padding(.horizontal, notesTextInset)
                .padding(.vertical, 6 * panelScale)
                .overlay(alignment: .topLeading) {
                    if notes.text.isEmpty && notes.isEditable {
                        Text("Jot something down.")
                            .panelFont(size: 13)
                            .foregroundColor(TerminalColors.dimmedText)
                            .padding(.horizontal, cardBleed)
                            .padding(.vertical, 6 * panelScale)
                            .allowsHitTesting(false)
                    }
                }
                .overlay(alignment: .topLeading) { doneTicks }
            footer
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, cardBleed)
                .padding(.bottom, 6 * panelScale)
        }
            .background(RoundedRectangle(cornerRadius: themedRadius(6)).fill(TerminalColors.subtleBackground))
            // The classic page bleeds into its inset; a card has its own padding.
            .padding(.horizontal, cardPage == nil ? -cardBleed : 0)
    }

    private var wordCount: Text {
        let count = PlannerNotes.wordCount(in: notes.text)
        return Text(String(localized: "\(count) words", comment: "Notes kicker: live word count, pluralised by count"))
            .monospacedDigit()
    }

    @ViewBuilder
    private var footer: some View {
        if !notes.isEditable {
            notesUnreadableNotice
        } else if sentFromNotes, let progress = dispatch.progress, dispatch.isSending || dispatch.statusIsError {
            LaunchLine(progress: progress)
        } else if sentFromNotes, dispatch.statusIsError, let status = dispatch.status {
            notesErrorHint(status)
        } else if let failedHint {
            notesErrorHint(failedHint)
        } else if !hasSide, let hint = availableHint(separator: " · ") {
            notesHint(hint)
        }
    }

    private func availableHint(separator: String) -> String? {
        if ExtensionID.dispatch.isOn(), DispatchBackend.current != nil { return hintText(canSend: true, separator: separator) }
        if store.remindersAccess == .granted { return hintText(canSend: false, separator: separator) }
        return nil
    }

    /// Both key hints live here so they stay visible once typing starts; each shows only when its feature is available.
    private func hintText(canSend: Bool, separator: String) -> String {
        var parts: [String] = []
        if store.remindersAccess == .granted { parts.append(String(localized: "⌘↩ makes a task")) }
        if canSend { parts.append(String(localized: "⇧⌘↩ sends to an agent")) }
        return parts.joined(separator: separator)
    }

    /// Quiet on purpose: the notes file is untouched, so nothing is lost; it just can't be edited here.
    private var notesUnreadableNotice: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4 * panelScale) {
            Image(systemName: "exclamationmark.triangle")
                .panelIcon(size: 9, weight: .semibold)
                .accessibilityHidden(true)
            Text("Couldn't open your notes file. Changes aren't being saved.")
                .panelFont(size: 10)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(TerminalColors.secondaryText)
        .accessibilityElement(children: .combine)
    }

    private func notesErrorHint(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4 * panelScale) {
            Image(systemName: "exclamationmark.triangle.fill")
                .panelIcon(size: 9, weight: .semibold)
                .accessibilityHidden(true)
            Text(text)
                .panelFont(size: 10)
        }
        .foregroundColor(TerminalColors.red)
    }

    /// A tick after each "→" line whose reminder is done; it pops in, or simply appears under Reduce Motion and Still.
    private func notesHint(_ text: String) -> some View {
        Text(text)
            .panelFont(size: 10)
            .foregroundColor(TerminalColors.secondaryText)
    }

    private var doneTicks: some View {
        let pop = Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
        let transition: AnyTransition = pop != nil ? .scale(scale: 0.3).combined(with: .opacity) : .opacity
        return ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(ticks) { tick in
                Image(systemName: "checkmark")
                    .panelIcon(size: 9, weight: .bold)
                    .foregroundColor(NightPalette.glowInk)
                    .frame(width: 12 * panelScale, height: 12 * panelScale)
                    .offset(x: tick.point.x + 3 * panelScale, y: tick.point.y - 6 * panelScale)
                    .transition(transition)
                    .accessibilityLabel(String(localized: "\(tick.title) is done in Reminders"))
            }
        }
        .padding(.horizontal, notesTextInset)
        .padding(.vertical, 6 * panelScale)
        .clipped()
        .allowsHitTesting(false)
        .animation(pop, value: ticks.map(\.id))
    }

    /// ⌘⇧↩: the line becomes a new Claude task, marked "⇢" as one undoable edit. The store announces how the launch ends.
    private func sendLineToAgent(caret offset: Int) -> NotesCommandReturn {
        guard notes.isEditable else { return .ignored }
        let text = notes.text
        let caret = String.Index(utf16Offset: min(offset, text.utf16.count), in: text)
        guard let extraction = PlannerNotes.extractTaskFromLine(in: text, at: caret, marker: "⇢ ") else { return .ignored }
        if let reason = dispatch.startFromNotes(extraction.taskTitle) {
            failedHint = reason
            AccessibilityNotification.Announcement(reason).post()
            return .handled
        }
        sentFromNotes = true
        return .replaced(text: extraction.newText, caret: extraction.newCaret.utf16Offset(in: extraction.newText))
    }

    private func convertLineToTask(caret offset: Int) -> NotesCommandReturn {
        guard notes.isEditable else { return .ignored }
        let text = notes.text
        let caret = String.Index(utf16Offset: min(offset, text.utf16.count), in: text)
        guard let extraction = PlannerNotes.extractTaskFromLine(in: text, at: caret) else {
            return .ignored
        }
        guard let added = store.addReminder(title: extraction.taskTitle) else {
            let reason = store.remindersAccess == .granted
                ? String(localized: "Couldn't save the task. Check Reminders and try again.")
                : String(localized: "Allow Reminders in Day › Today to make tasks.")
            failedHint = reason
            AccessibilityNotification.Announcement(reason).post()
            return .handled
        }
        notes.link(line: extraction.taskTitle, toReminder: added.id)
        return .replaced(text: extraction.newText, caret: extraction.newCaret.utf16Offset(in: extraction.newText))
    }
}
