import SwiftUI

struct GitBranchLabel: View {
    let branch: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsCopyConfirmation = false
    @State private var copyConfirmationTask: Task<Void, Never>?
    @State private var isHovered = false

    var body: some View {
        Button {
            HapticService.shared.playToggle()
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(branch, forType: .string)
            copyConfirmationTask?.cancel()
            withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
                showsCopyConfirmation = true
            }
            copyConfirmationTask = Task {
                try? await Task.sleep(for: .seconds(1.2))
                guard !Task.isCancelled else { return }
                withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
                    showsCopyConfirmation = false
                }
            }
        } label: {
            HStack(spacing: 3) {
                (showsCopyConfirmation
                    ? Image(systemName: "checkmark")
                    : Image(systemName: "arrow.triangle.branch"))
                    .renderingMode(.template)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(height: 10)
                    .contentTransition(reduceMotion || ThemeStore.shared.resolved.motion == .still ? .identity : .symbolEffect(.replace))
                Text(showsCopyConfirmation ? String(localized: "Copied!") : branch)
                    .panelFont(size: 11, weight: .medium)
                    .underline(isHovered)
                    .lineLimit(1)
                    .contentTransition(.opacity)
            }
            .foregroundColor(TerminalColors.gitBranch)
            .widenHitArea(h: 4, v: 5)
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .help(String(localized: "Copy branch name"))
        .accessibilityLabel(branch)
        .accessibilityHint(String(localized: "Copies the branch name"))
    }
}
