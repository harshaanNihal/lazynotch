import Foundation
import SwiftUI

/// A one-line box that types a message into the agent's terminal pane and submits it.
struct AgentReplyField: View {
    let target: TerminalTarget
    /// A permission or question card is waiting: a reply typed now could be read as its answer.
    var isBlocked = false
    @State private var text = ""
    @State private var sendFailed = false
    @State private var isSending = false
    @FocusState private var isFocused: Bool
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage

    var body: some View {
        VStack(alignment: .leading, spacing: 2 * panelScale) {
        HStack(spacing: 6 * panelScale) {
            let placeholder = isBlocked ? String(localized: "Answer the request above first") : String(localized: "Reply to this agent…")
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .focused($isFocused)
                .disabled(isBlocked)
                .onSubmit(send)
                // Drawn here rather than as the field's prompt, which AppKit paints in its own grey.
                .overlay(alignment: .leading) {
                    if text.isEmpty {
                        Text(placeholder)
                            .panelFont(size: 12)
                            .foregroundColor(TerminalColors.dimmedText)
                            .lineLimit(1)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityLabel(placeholder)
            if text.isEmpty, !isBlocked, AppSettings.showKeysOnRequestCards() {
                KeyCap(text: "⌘R").accessibilityHidden(true)
            }
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .panelIcon(size: 11, weight: .bold)
                    .foregroundColor(sendInk)
                    .frame(width: (cardPage == nil ? 24 : 28) * panelScale, height: (cardPage == nil ? 24 : 28) * panelScale)
                    .background {
                        if cardPage != nil, !text.isEmpty {
                            RoundedRectangle(cornerRadius: themedRadius(9) * panelScale, style: .continuous)
                                .fill(ThemeStore.shared.resolved.palette.aliveInk)
                        }
                    }
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .disabled(text.isEmpty || isSending || isBlocked)
            .accessibilityLabel(String(localized: "Send to agent"))
        }
        .modifier(ReplyWell(isOn: cardPage != nil, focus: { isFocused = true }))
            if sendFailed {
                Text("Couldn't send. Open the terminal (⌘J).")
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
            }
        }
        // Space, not a rule, sets it off from the feed.
        .padding(.top, 4 * panelScale)
        .padding(.bottom, cardPage == nil ? 6 * panelScale : 0)
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckFocusReplyField)) { _ in
            if !isBlocked { isFocused = true }
        }
    }

    private var sendInk: Color {
        if text.isEmpty { return NightPalette.slate }
        return cardPage == nil ? NightPalette.glowInk : ThemeStore.shared.resolved.palette.onAliveInk
    }

    private func send() {
        let message = text
        guard !message.isEmpty, !isSending, !isBlocked else { return }
        isSending = true
        sendFailed = false
        Task {
            let sent = await TerminalBackends.send(to: target, text: message)
            isSending = false
            // Keep the typed text when the send fails, unless the user has already typed something new.
            if sent { if text == message { text = "" } } else { sendFailed = true }
        }
    }
}

/// On a card the reply line is a sunk field; the classic panel leaves it bare.
private struct ReplyWell: ViewModifier {
    let isOn: Bool
    let focus: () -> Void
    @Environment(\.panelScale) private var panelScale

    func body(content: Content) -> some View {
        if isOn {
            content
                .padding(.leading, 12 * panelScale)
                .padding(.trailing, 6 * panelScale)
                .padding(.vertical, 5 * panelScale)
                .contentShape(Rectangle())
                .onTapGesture(perform: focus)
                .cardSink(radius: 12 * panelScale)
        } else {
            content
        }
    }
}
