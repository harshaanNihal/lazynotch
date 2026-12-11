import SwiftUI

/// The Fleet page's masthead: serif flock-state headline and bulk read-only approval action.
struct FleetMasthead: View {
    let headline: String
    let isNeedsYou: Bool
    let sessionStore: SessionStore

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let selectAnimation = Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
        let safeCount = SessionStore.approvableSafePermissionSessions(from: sessionStore.sortedSessions).count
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
    }
}
