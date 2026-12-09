import AppKit
import SwiftUI

/// What the feed shows when there is nothing to read: a sleeping creature and what to do next.
struct FleetEmptyState: View {
    let hasMembers: Bool
    let readHooklessAgentActivity: Bool
    /// The strip's first column shares this; nil when the creature should not travel.
    let jarNamespace: Namespace.ID?
    let onOpenSettings: () -> Void
    @Environment(\.panelScale) private var panelScale
    // Reading it parses each agent's config files, so it's checked on appear rather than per render.
    @State private var hooksInstalled: Bool?

    var body: some View {
        VStack(spacing: 8) {
            if !hasMembers {
                // Decorative: the text below says nothing is running.
                VStack(spacing: 3 * panelScale) {
                    GlowPet(mood: .asleep, size: 22 * panelScale)
                        .frame(width: 22 * 1.3 * panelScale, height: 22 * 1.2 * panelScale, alignment: .bottom)
                        .modifier(MatchedLanding(id: FlockStrip.jarLandingId, namespace: jarNamespace))
                    Rectangle()
                        .fill(NightPalette.slateDeep.opacity(0.5))
                        .frame(width: 60 * panelScale, height: 1)
                }
                .padding(.bottom, 4 * panelScale)
                .accessibilityHidden(true)
            }
            // onAppear runs before the first frame, so this is set by the time anything draws.
            if let hooksInstalled {
                let presenceOnly = hooksInstalled && hasMembers
                let title = presenceOnly
                    ? String(localized: "No activity from these agents yet")
                    : hooksInstalled ? String(localized: "Waiting for activity") : String(localized: "Hooks not installed")
                let subtitle = presenceOnly
                    ? (readHooklessAgentActivity
                        ? String(localized: "Click an agent without hooks to see what it's doing.")
                        : String(localized: "NotchDeck can see these agents running, but not what they are doing. Click one to jump to its terminal."))
                    : hooksInstalled
                    ? String(localized: "Start Claude Code, Codex or Devin to begin tracking")
                    : String(localized: "Open settings to set up Claude Code, Codex or Devin integration")

                MorphingText(
                    text: title,
                    fontSize: 14,
                    fontWeight: .medium,
                    color: TerminalColors.secondaryText,
                    alignment: .center
                )
                MorphingText(
                    text: subtitle,
                    fontSize: 12,
                    color: TerminalColors.dimmedText,
                    alignment: .center,
                    lineLimit: 2
                )
                if !hooksInstalled {
                    Button(action: onOpenSettings) {
                        Text("Set up hooks")
                            .panelFont(size: 11, weight: .semibold)
                            .foregroundColor(TerminalColors.primaryText)
                            .padding(.horizontal, 12 * panelScale)
                            .padding(.vertical, 5 * panelScale)
                            .background(RoundedRectangle(cornerRadius: themedRadius(10), style: .continuous).fill(TerminalColors.primaryText.opacity(0.14)))
                    }
                    .buttonStyle(PressableButtonStyle())
                    .padding(.top, 4 * panelScale)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .onAppear(perform: refreshHooksInstalled)
        // Forget it while hidden, so the next appearance doesn't morph from a stale title.
        .onDisappear { hooksInstalled = nil }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshHooksInstalled()
        }
        .onReceive(NotificationCenter.default.publisher(for: .notchiLaunchHookInstallDidFinish)) { _ in
            refreshHooksInstalled()
        }
    }

    private func refreshHooksInstalled() {
        hooksInstalled = IntegrationCoordinator.shared.hasAnyInstalledHooks()
    }
}
