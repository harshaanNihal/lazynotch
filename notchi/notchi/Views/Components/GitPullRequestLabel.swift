import SwiftUI

struct GitPullRequestLabel: View {
    let pullRequest: GitPullRequest
    @State private var isHovered = false

    var body: some View {
        Button {
            HapticService.shared.playNavigationTap()
            if let url = URL(string: pullRequest.url) {
                NSWorkspace.shared.open(url)
            }
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "arrow.triangle.pull")
                    .renderingMode(.template)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 10)
                Text(verbatim: "#\(pullRequest.number)")
                    .panelFont(size: 11, weight: .medium)
                    .underline(isHovered)
            }
            .foregroundColor(TerminalColors.pullRequest)
            .widenHitArea(h: 4, v: 5)
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .help(String(localized: "Open pull request"))
        .accessibilityLabel(String(localized: "Pull request #\(pullRequest.number)"))
        .accessibilityHint(String(localized: "Opens in browser"))
    }
}
