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
                    .foregroundColor(text.isEmpty ? NightPalette.slate : NightPalette.glowInk)
                    .frame(width: 24 * panelScale, height: 24 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .disabled(text.isEmpty || isSending || isBlocked)
            .accessibilityLabel(String(localized: "Send to agent"))
        }
            if sendFailed {
                Text("Couldn't send. Open the terminal (⌘J).")
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
            }
        }
        // Space, not a rule, sets it off from the feed.
        .padding(.top, 4 * panelScale)
        .padding(.bottom, 6 * panelScale)
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckFocusReplyField)) { _ in
            if !isBlocked { isFocused = true }
        }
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
