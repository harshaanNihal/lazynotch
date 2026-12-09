import Foundation
import SwiftUI

/// A one-line box that types a message into the agent's terminal pane and submits it.
struct AgentReplyField: View {
    let target: TerminalTarget
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            TextField("", text: $text, prompt: Text(String(localized: "Reply to this agent…")).foregroundColor(TerminalColors.dimmedText))
                .textFieldStyle(.plain)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .focused($isFocused)
                .onSubmit(send)
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .panelFont(size: 11, weight: .bold)
                    .foregroundColor(ThemeStore.shared.resolved.palette.onAliveInk)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(text.isEmpty ? NightPalette.slate : NightPalette.glowInk))
            }
            .buttonStyle(.plain)
            .disabled(text.isEmpty)
            .accessibilityLabel(String(localized: "Send to agent"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous).fill(NightPalette.well))
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckFocusReplyField)) { _ in
            isFocused = true
        }
    }

    private func send() {
        TerminalBackends.reply(to: target, text: text)
        text = ""
    }
}
