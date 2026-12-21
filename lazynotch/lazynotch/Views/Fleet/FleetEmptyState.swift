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
    // Reading it parses each agent's config files, so it runs off the main thread.
    @State private var hooksInstalled: Bool?
    @State private var hooksCheckTask: Task<Void, Never>?
    /// The agents whose hooks are installed, named the way the rest of the app names them.
    @State private var installedAgents = ""
    /// Read in `body`, so the view redraws when a provider's health changes.
    private var brokenItems: [HookHealthItem] { HookHealthService.shared.brokenItems }

    /// What is wrong, naming the provider: the first broken one, plus a count of the rest.
    static func brokenSubtitle(for items: [HookHealthItem]) -> String? {
        guard let first = items.first, let reason = first.state.reason else { return nil }
        let name = first.provider.displayName
        let line = String(localized: "\(name): \(reason)")
        guard items.count > 1 else { return line }
        let more = items.count - 1
        return String(localized: "\(line) (+\(more) more)")
    }

    var body: some View {
        VStack(spacing: 8 * panelScale) {
            if !hasMembers {
                // Decorative: the text below says nothing is running.
                VStack(spacing: 4 * panelScale) {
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
                let broken = brokenItems
                let brokenSubtitle = Self.brokenSubtitle(for: broken)
                let presenceOnly = hooksInstalled && hasMembers
                let title = presenceOnly
                    ? String(localized: "No activity from these agents yet")
                    : String(localized: "No agents yet")
                let subtitle = brokenSubtitle ?? (presenceOnly
                    ? (readHooklessAgentActivity
                        ? String(localized: "Click an agent without hooks to see what it’s doing.")
                        : String(localized: "lazyNotch can see these agents running, but not what they are doing. Click one to jump to its terminal."))
                    : hooksInstalled
                    ? String(localized: "Start one in a terminal and it shows up here.")
                    : String(localized: "lazyNotch needs its hooks to see your agents."))

                PanelHeadline(title)
                    .multilineTextAlignment(.center)
                MorphingText(
                    text: subtitle,
                    fontSize: 12,
                    color: TerminalColors.secondaryText,
                    alignment: .center,
                    lineLimit: 3
                )
                if hooksInstalled && !presenceOnly && broken.isEmpty {
                    Text(verbatim: installedAgents)
                        .panelMachineText()
                        .padding(.top, 2 * panelScale)
                }
                if !broken.isEmpty {
                    PanelTextAction(title: "Reconnect", action: onOpenSettings)
                        .padding(.top, 4 * panelScale)
                } else if !hooksInstalled {
                    PanelTextAction(title: "Set up hooks", action: onOpenSettings)
                        .padding(.top, 4 * panelScale)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .onAppear(perform: refreshHooksInstalled)
        // Forget it while hidden, so the next appearance doesn't morph from a stale title.
        .onDisappear {
            hooksCheckTask?.cancel()
            hooksCheckTask = nil
            hooksInstalled = nil
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshHooksInstalled()
        }
        .onReceive(NotificationCenter.default.publisher(for: .lazyNotchLaunchHookInstallDidFinish)) { _ in
            refreshHooksInstalled()
        }
    }

    private func refreshHooksInstalled() {
        HookHealthService.shared.refresh()
        hooksCheckTask?.cancel()
        hooksCheckTask = Task {
            let installed = await Task.detached(priority: .utility) {
                AgentProvider.hooked.filter { IntegrationCoordinator.shared.isInstalled(for: $0) }
            }.value
            guard !Task.isCancelled else { return }
            hooksInstalled = !installed.isEmpty
            installedAgents = installed.map(\.displayName).joined(separator: " · ")
        }
    }
}
