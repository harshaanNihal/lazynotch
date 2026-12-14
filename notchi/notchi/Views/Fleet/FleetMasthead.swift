import SwiftUI

/// The Fleet page's masthead: serif flock-state headline and bulk read-only approval action.
struct FleetMasthead: View {
    let headline: String
    let isNeedsYou: Bool
    let sessionStore: SessionStore
    let onOpenProviders: () -> Void

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let selectAnimation = Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
        let safeCount = SessionStore.approvableSafePermissionSessions(from: sessionStore.sortedSessions).count
        let brokenHooks = sessionStore.sortedSessions.isEmpty ? [] : HookHealthService.shared.brokenItems
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 0) {
                Text(headline)
                    .panelHeadline(isNeedsYou: isNeedsYou)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .layoutPriority(-1)
                    .accessibilityAddTraits(.isHeader)
                    .contentTransition(.numericText())
                    .animation(selectAnimation, value: headline)
                if safeCount > 0 {
                    Spacer(minLength: 10 * panelScale)
                    ApproveAllSafeButton(sessionStore: sessionStore)
                        .transition(.opacity)
                }
            }
            .frame(minHeight: PanelPageTabs.height * panelScale)
            .animation(selectAnimation, value: safeCount > 0)

            // Live sessions that will never report: say so once, above the list, instead of a silent feed.
            if !brokenHooks.isEmpty {
                HookBrokenBanner(items: brokenHooks, onReconnect: {
                    for item in brokenHooks where item.isReconnectable { HookHealthService.shared.reconnect(item) }
                }, onSetUp: onOpenProviders)
                .transition(.opacity)
            }
        }
        .animation(selectAnimation, value: brokenHooks.isEmpty)
    }
}
