import SwiftUI

extension SettingsScreen {
    /// Settings pages that hold no project, folder, session or account name. Anything else stays covered while quiet.
    var isNamelessWhileQuiet: Bool {
        switch self {
        case .general, .extensions, .appearance, .alerts, .themes, .usageRing: true
        case .providers, .checkSetup, .localServices, .extension, .claudeAccount, .approvals, .privacy, .devinCloud: false
        }
    }
}

/// While quiet, the panel's content is replaced, not covered, so no shortcut can act on something unseen.
struct QuietGate<Content: View>: View {
    var quiet: CallQuiet = .shared
    let route: PanelRoute
    let sessions: [SessionData]
    let needsYouCount: Int
    let settingsPath: Binding<[SettingsScreen]>
    @ViewBuilder let content: () -> Content

    var body: some View {
        if !quiet.isHidden {
            content()
        } else if route.isSettings, route.settingsPath.last?.isNamelessWhileQuiet ?? true {
            // Settings alone: the panel it normally sits in keeps the fleet's receivers alive.
            PanelSettingsView(path: settingsPath)
        } else {
            QuietCoverView(
                sessions: sessions, needsYouCount: needsYouCount, isManual: quiet.quietNow,
                onShow: { quiet.revealed = true },
                onEnd: { if quiet.quietNow { quiet.quietNow = false } else { quiet.notInACall() } }
            )
        }
    }
}

struct QuietCoverView: View {
    static let maxCreatures = 6

    let sessions: [SessionData]
    let needsYouCount: Int
    let isManual: Bool
    let onShow: () -> Void
    let onEnd: () -> Void
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let palette = ThemeStore.shared.resolved.palette
        VStack(spacing: 6 * panelScale) {
            VStack(alignment: .leading, spacing: 4 * panelScale) {
                PanelHeadline(isManual ? String(localized: "Quiet now") : String(localized: "You're in a call"))
                Text("Names and messages are hidden. Sounds are off.")
                    .panelFont(size: 11)
                    .foregroundColor(TerminalColors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)
            HStack(spacing: 10 * panelScale) {
                ForEach(sessions.prefix(Self.maxCreatures), id: \.id) { session in
                    GlowPet(
                        mood: PetMood(task: session.state.task, isProcessing: session.isProcessing),
                        size: 34 * panelScale, waitingSince: session.waitingSince,
                        mascotSlot: MascotSlot(session.provider), emotion: session.mascotEmotion,
                        compacting: session.state.task == .compacting
                    )
                }
                if sessions.count > Self.maxCreatures {
                    Text(verbatim: "+\(sessions.count - Self.maxCreatures)")
                        .panelFont(size: 12, weight: .semibold)
                        .foregroundColor(TerminalColors.secondaryText)
                }
            }
            .accessibilityHidden(true)
            Spacer(minLength: 0)

            if needsYouCount > 0 {
                Text(needsYouCount == 1 ? String(localized: "1 agent needs you") : String(localized: "\(needsYouCount) agents need you"))
                    .panelFont(size: 12, weight: .semibold)
                    .foregroundColor(palette.needsYouInk)
            }
            Button(action: onShow) {
                Text("Show")
                    .panelFont(size: 12, weight: .semibold)
                    .foregroundColor(palette.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 30 * panelScale)
                    .background(RoundedRectangle(cornerRadius: themedRadius(11), style: .continuous).fill(NightPalette.glow))
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            PanelTextAction(title: isManual ? "Turn off Quiet now" : "Not in a call", role: .quiet, hover: .well, action: onEnd)
        }
        .panelContentInset()
        .padding(.vertical, 10 * panelScale)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
