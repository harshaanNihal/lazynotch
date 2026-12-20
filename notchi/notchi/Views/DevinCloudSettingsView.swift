import SwiftUI

/// Connects Notchfly to Devin's API, opened from Devin Cloud's row in Providers. Nothing is sent until a token is saved.
struct DevinCloudSettingsView: View {
    private enum ConnectState: Equatable {
        case idle
        case connecting
        case tokenRejected
        case failed
        case disconnectFailed
    }

    var service: DevinCloudService = .shared

    @State private var tokenInput = ""
    @State private var connectState: ConnectState = .idle
    @FocusState private var isTokenFocused: Bool

    private static let tokenPlaceholder = "cog_..."
    private static let tokenFieldMinWidth: CGFloat = 180
    private static let tokenFieldMaxWidth: CGFloat = 260

    private var isConnected: Bool {
        service.connection == .connected
    }

    private var hasTokenInput: Bool {
        !tokenInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            Text("Shows your sessions running on Devin's servers. Paste a personal access token from Devin's settings. Notchfly keeps it in the Keychain and asks api.devin.ai every 10 to 60 seconds.")
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            SettingsRowView(icon: "key", title: "API key") {
                HStack(spacing: 6) {
                    statusBadge
                    if !isConnected { tokenField }
                }
            }

            if isConnected {
                PanelTextAction(title: "Disconnect", icon: "xmark.circle", role: .quiet, action: disconnect)
            } else {
                PanelTextAction(title: "Get an API key", icon: "arrow.up.right", role: .quiet) {
                    NSWorkspace.shared.open(DevinCloudService.tokenSettingsURL)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: tokenInput) { _, _ in
            if connectState != .connecting { connectState = .idle }
        }
    }

    @ViewBuilder
    private var statusBadge: some View {
        if connectState == .disconnectFailed {
            SettingsStatusBadge(text: String(localized: "Couldn't disconnect"), color: TerminalColors.red)
        } else if isConnected {
            SettingsStatusBadge(text: String(localized: "Connected"), color: NightPalette.glowInk)
        } else if connectState == .connecting {
            SettingsStatusBadge(text: String(localized: "Checking…"), color: TerminalColors.secondaryText)
        } else if connectState == .tokenRejected || (connectState == .idle && service.connection == .tokenRejected && tokenInput.isEmpty) {
            // The saved token's rejection stops applying once the user starts typing a replacement.
            SettingsStatusBadge(text: String(localized: "Token rejected"), color: TerminalColors.red)
        } else if connectState == .failed {
            SettingsStatusBadge(text: String(localized: "Couldn't connect"), color: TerminalColors.red)
        }
    }

    private var tokenField: some View {
        SecureField("", text: $tokenInput, prompt: Text(verbatim: Self.tokenPlaceholder).foregroundColor(TerminalColors.dimmedText))
            .textFieldStyle(.plain)
            .settingsTextFieldStyle()
            .focused($isTokenFocused)
            .frame(minWidth: Self.tokenFieldMinWidth, maxWidth: Self.tokenFieldMaxWidth)
            .onSubmit(connect)
            .accessibilityLabel(String(localized: "Devin API key"))
    }

    /// Runs on Return only, so a half-pasted token is never sent. The service saves only a token Devin accepted.
    private func connect() {
        guard hasTokenInput, connectState != .connecting else { return }
        connectState = .connecting
        let token = tokenInput
        Task {
            do {
                try await service.connect(token: token, isStillWanted: { tokenInput == token })
                tokenInput = ""
                connectState = .idle
            } catch {
                guard tokenInput == token else {
                    connectState = .idle
                    return
                }
                connectState = (error as? DevinCloudAPIError) == .tokenRejected ? .tokenRejected : .failed
            }
        }
    }

    private func disconnect() {
        do {
            try service.disconnect()
            connectState = .idle
        } catch {
            connectState = .disconnectFailed
        }
    }
}
