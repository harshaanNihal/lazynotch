import Foundation
import SwiftUI

/// A one-line box that types a message into the agent's terminal pane and submits it.
struct AgentReplyField: View {
    let target: TerminalTarget
    @State private var text = ""
    @FocusState private var isFocused: Bool
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        HStack(spacing: 6 * panelScale) {
            TextField("", text: $text, prompt: Text(String(localized: "Reply to this agent…")).foregroundColor(TerminalColors.dimmedText))
                .textFieldStyle(.plain)
                .panelFont(size: 12)
                .foregroundColor(TerminalColors.primaryText)
                .focused($isFocused)
                .onSubmit(send)
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .panelIcon(size: 11, weight: .bold)
                    .foregroundColor(text.isEmpty ? NightPalette.slate : NightPalette.glowInk)
                    .frame(width: 22 * panelScale, height: 22 * panelScale)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(text.isEmpty)
            .accessibilityLabel(String(localized: "Send to agent"))
        }
        .padding(.vertical, 6 * panelScale)
        .overlay(alignment: .top) {
            Rectangle().fill(NightPalette.slateDeep).frame(height: 1).accessibilityHidden(true)
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchDeckFocusReplyField)) { _ in
            isFocused = true
        }
    }

    private func send() {
        TerminalBackends.reply(to: target, text: text)
        text = ""
    }
}
