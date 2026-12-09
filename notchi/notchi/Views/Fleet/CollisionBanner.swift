import SwiftUI

/// The red strip naming two sessions that touch the same file or tree.
struct CollisionBanner: View {
    let collision: MergeGuard.Collision
    let moreCount: Int
    let onShowBoth: () -> Void
    let onMute: (_ repoRoot: String) -> Void
    let onHover: () -> Void
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let showBothShape = RoundedRectangle(cornerRadius: themedRadius(10), style: .continuous)
        let bannerTitle = Text(MergeGuard.bannerTitle(for: collision, fileNameOnly: true))
            .panelFont(size: 11, weight: .medium)
            .foregroundColor(TerminalColors.primaryText)
            .lineLimit(1)
            .truncationMode(.middle)

        HStack(spacing: 6) {
            Image(systemName: "link")
                .panelIcon(size: 10, weight: .semibold)
                .foregroundColor(TerminalColors.red)
            if let filePath = collision.filePath, !filePath.isEmpty {
                bannerTitle
                    .help(SetupState.abbreviatingHomeInText(filePath))
            } else {
                bannerTitle
            }
            if moreCount > 0 {
                Text("+\(moreCount) more")
                    .panelFont(size: 10, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
                    .fixedSize()
            }
            Spacer(minLength: 6)
            Button(action: onShowBoth) {
                Text(String(localized: "Show both"))
                    .panelFont(size: 10, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .padding(.horizontal, 8 * panelScale)
                    .frame(minHeight: 22 * panelScale)
                    .background(showBothShape.fill(TerminalColors.primaryText.opacity(0.14)))
                    .contentShape(showBothShape)
            }
            .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Show both"))
            if let repoRoot = collision.repoRoot {
                Menu {
                    muteButton(repoRoot)
                } label: {
                    Image(systemName: "ellipsis")
                        .panelIcon(size: 10, weight: .semibold)
                        .foregroundColor(TerminalColors.secondaryText)
                        .frame(width: 20 * panelScale, height: 20 * panelScale)
                        .contentShape(Rectangle())
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel(String(localized: "More options"))
            }
        }
        .padding(.horizontal, 8 * panelScale)
        .padding(.vertical, 5 * panelScale)
        .background(
            RoundedRectangle(cornerRadius: themedRadius(6), style: .continuous)
                .fill(TerminalColors.red.opacity(0.12))
        )
        .contextMenu {
            if let repoRoot = collision.repoRoot {
                muteButton(repoRoot)
            }
        }
        .onHover { if $0 { onHover() } }
    }

    private func muteButton(_ repoRoot: String) -> some View {
        Button(String(localized: "Mute for this repo")) { onMute(repoRoot) }
    }
}
