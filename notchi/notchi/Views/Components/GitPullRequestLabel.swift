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
                if let mark {
                    Image(systemName: mark.symbol)
                        .panelIcon(size: 8, weight: .bold)
                        .foregroundColor(mark.color)
                }
            }
            .foregroundColor(TerminalColors.pullRequest)
            .widenHitArea(h: 4, v: 5)
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .help(statusSummary.map { "#\(pullRequest.number) \u{00B7} \($0)" } ?? String(localized: "Open pull request"))
        .accessibilityLabel(statusSummary.map { String(localized: "Pull request #\(pullRequest.number) \u{00B7} \($0)") }
            ?? String(localized: "Pull request #\(pullRequest.number)"))
        .accessibilityHint(String(localized: "Opens in browser"))
    }

    // Same marks as the session feed: slate tick for good, red cross for bad.
    private var mark: (symbol: String, color: Color)? {
        if pullRequest.checks == .failing || pullRequest.review == .changesRequested {
            return ("xmark", TerminalColors.red)
        }
        if pullRequest.checks == .passing || pullRequest.review == .approved {
            return ("checkmark", NightPalette.slate)
        }
        return nil
    }

    private var statusSummary: String? {
        var parts: [String] = []
        switch pullRequest.checks {
        case .failing: parts.append(String(localized: "checks failing"))
        case .passing: parts.append(String(localized: "checks passing"))
        case .pending: parts.append(String(localized: "checks pending"))
        case .none: break
        }
        switch pullRequest.review {
        case .approved: parts.append(String(localized: "approved"))
        case .changesRequested: parts.append(String(localized: "changes requested"))
        case .reviewRequired: parts.append(String(localized: "review required"))
        case .none: break
        }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}
