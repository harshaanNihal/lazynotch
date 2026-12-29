import SwiftUI

/// Phone's settings: connecting the user's own bot, then what it sends and when.
struct PhoneSettingsView: View {
    @AppStorage(PhoneStore.requestKey) private var sendsRequest = false
    @AppStorage(PhoneStore.finishedKey) private var tellsFinished = false
    @AppStorage(PhoneStore.delayKey) private var delay = 30
    @State private var keyInput = ""
    @Environment(\.panelScale) private var panelScale
    private var store: PhoneStore { .shared }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            if !store.hasKey { bot } else if !store.isPaired { pairing } else { connected }
            if let trouble { SettingsHint(trouble) }
            SettingsHint("Messages go through Telegram, and Telegram can read them. A chat with a bot is not end-to-end encrypted.")
        }
    }

    private var trouble: LocalizedStringKey? {
        switch store.trouble {
        case .badKey: "Telegram doesn't accept this key. Copy it from BotFather again."
        case .usedElsewhere: "Another program is using this bot. Give lazyNotch a bot of its own."
        case .offline: "Telegram can't be reached right now. lazyNotch keeps trying."
        case nil: nil
        }
    }

    @ViewBuilder
    private var bot: some View {
        SettingsRowView(icon: "1.circle", title: "Make a bot") {
            PanelTextAction(title: "Open BotFather") { open("https://t.me/BotFather") }
        }
        SettingsHint("In Telegram, send /newbot to BotFather and follow its questions. It gives you a key.")
        SettingsRowView(icon: "2.circle", title: "Paste its key") {
            SecureField("", text: $keyInput, prompt: Text(verbatim: "123456:ABC...").foregroundColor(TerminalColors.dimmedText))
                .textFieldStyle(.plain)
                .settingsTextFieldStyle()
                .frame(minWidth: 150, maxWidth: 260)
                .disabled(store.isChecking)
                .onSubmit {
                    let key = keyInput.trimmingCharacters(in: .whitespacesAndNewlines)
                    keyInput = ""
                    if !key.isEmpty { Task { await store.connect(key) } }
                }
                .accessibilityLabel(Text("Telegram bot key"))
        }
        SettingsHint("Press Return to save it. lazyNotch keeps it in the Keychain.")
    }

    @ViewBuilder
    private var pairing: some View {
        SettingsRowView(icon: "3.circle", title: "Send this code to your bot") {
            if let code = store.code {
                Text(verbatim: code.prefix(3) + " " + code.suffix(3))
                    .panelFont(size: 17, weight: .semibold, tabular: true)
                    .foregroundColor(TerminalColors.primaryText)
                    .textSelection(.enabled)
                    .accessibilityLabel(Text(verbatim: code.map(String.init).joined(separator: " ")))
            } else {
                PanelTextAction(title: "Show a code") { store.newCode() }
            }
        }
        SettingsHint("The chat that sends it is the only one lazyNotch will ever answer. A code works for 10 minutes and allows 5 tries.")
        HStack(spacing: 12 * panelScale) {
            if let name = store.botName { PanelTextAction(title: "Open your bot") { open("https://t.me/" + name) } }
            PanelTextAction(title: "Remove the bot", role: .quiet) { store.disconnect() }
        }
        .padding(.leading, SettingsRowView<EmptyView>.titleInset(panelScale: panelScale))
    }

    @ViewBuilder
    private var connected: some View {
        SettingsRowView(icon: "iphone", title: "Connected") {
            HStack(spacing: 10 * panelScale) {
                PanelTextAction(title: "Send a test") { store.sendTest() }
                PanelTextAction(title: "Disconnect", role: .quiet) { store.disconnect() }
            }
        }
        SettingsChoiceRow(
            title: "What it sends", icon: "text.bubble", selection: $sendsRequest, options: [false, true],
            name: { $0 ? String(localized: "The full request") : String(localized: "Only which agent") },
            hint: "To answer from the phone, send the full request. Commands and file contents can hold private things. Risky requests, and “always allow”, stay on the Mac."
        )
        SettingsChoiceRow(
            title: "Wait before sending", icon: "timer", selection: $delay, options: PhoneStore.delays,
            name: { seconds in
                seconds == 0 ? String(localized: "Send at once")
                    : Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
            },
            hint: "Nothing is sent when you answer on the Mac first."
        )
        SettingsToggleRow(
            icon: "checkmark.circle", title: "Also when an agent finishes",
            hint: "Reply to that message to give it more work. It is typed into the agent's terminal, in Herdr, tmux and WezTerm.",
            isOn: tellsFinished, action: { tellsFinished.toggle() }
        )
    }

    private func open(_ address: String) {
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
    }
}
