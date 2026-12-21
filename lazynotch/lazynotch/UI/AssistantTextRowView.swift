//
//  AssistantTextRowView.swift
//  lazynotch
//
//  The agent's side of the conversation: plain text on the left, cut to a few lines until it is opened.
//

import SwiftUI

struct AssistantTextRowView: View {
    let message: AssistantMessage
    /// Where the row sits on Neo Mirai's spine; nil in every other pack.
    let neoRail: NeoRailPosition?
    /// The newest reply is what the user opened the panel for, so it gets most of the feed before it is cut.
    var isNewest = false
    var onExpansionChange: ((Bool) -> Void)? = nil

    @State private var isExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @State private var markerCenterY: CGFloat = 12.5
    @State private var fullHeight: CGFloat = 0
    /// About eight lines of body text.
    private static let collapsedHeight: CGFloat = 130
    private static let newestCollapsedHeight: CGFloat = 210
    /// More than fits the collapsed height at any width, so a very long reply isn't laid out whole while closed.
    private static let collapsedLength = 1200

    var body: some View {
        rowContent(isNeoMirai: neoRail != nil)
            .padding(.vertical, 6 * panelScale)
            .contentShape(Rectangle())
            .onTapGesture(perform: toggleExpansion)
            // A Button would take the clicks that select text; focus plus Space or Return keeps the row reachable from the keyboard.
            .focusable(isTruncatable)
            .onKeyPress(keys: [.space, .return]) { _ in
                guard isTruncatable else { return .ignored }
                toggleExpansion()
                return .handled
            }
            .accessibilityAddTraits(isTruncatable ? .isButton : [])
            .accessibilityValue(isTruncatable ? (isExpanded ? String(localized: "Expanded") : String(localized: "Collapsed")) : "")
            .accessibilityAction(named: isExpanded ? String(localized: "Collapse") : String(localized: "Expand")) {
                toggleExpansion()
            }
            .neoRailRow(
                position: neoRail,
                isFinished: true,
                markerClearance: 0,
                markerCenterY: markerCenterY
            )
    }

    private func toggleExpansion() {
        guard isTruncatable else { return }
        let nextExpandedState = !isExpanded
        withAnimation(ThemeStore.shared.resolved.motion == .still || reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            isExpanded = nextExpandedState
        }
        onExpansionChange?(nextExpandedState)
    }

    private func rowContent(isNeoMirai: Bool) -> some View {
        HStack(alignment: .top, spacing: isNeoMirai ? NeoRail.spacing : 8 * panelScale) {
            if isNeoMirai {
                Circle()
                    .fill(NightPalette.slate)
                    .frame(width: 5, height: 5)
                    .frame(width: NeoRail.gutterWidth)
                    .trackNeoRailMarkerCenter($markerCenterY)
                    .padding(.top, 6 * panelScale)
            }

            // Swap instantly: both views start with the same text, so the default crossfade shows it doubled.
            if isExpanded {
                MarkdownText(cleanedText)
                    .textSelection(.enabled)
                    .transition(.identity)
            } else {
                collapsedText
                    .transition(.identity)
            }

            Spacer(minLength: 20 * panelScale)
        }
        // Closed, it sits where the text fades, which is where the eye runs out of reply.
        .overlay(alignment: isExpanded ? .topTrailing : .bottomTrailing) {
            if isTruncatable {
                Image(systemName: "chevron.right")
                    .panelIcon(size: 12, weight: .semibold)
                    .foregroundColor(TerminalColors.secondaryText)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
            }
        }
    }

    private var collapsedText: some View {
        MarkdownText(String(cleanedText.prefix(Self.collapsedLength)))
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fullHeight = $0 }
            .frame(maxHeight: collapsedHeight, alignment: .top)
            .clipped()
            .mask {
                LinearGradient(
                    stops: [.init(color: .black, location: 0.7), .init(color: isTruncatable ? .clear : .black, location: 1)],
                    startPoint: .top, endPoint: .bottom
                )
            }
    }

    private var collapsedHeight: CGFloat {
        (isNewest ? Self.newestCollapsedHeight : Self.collapsedHeight) * PanelTypography.fontScale(panelScale: panelScale)
    }

    private var isTruncatable: Bool {
        isExpanded || fullHeight > collapsedHeight + 1 || cleanedText.count > Self.collapsedLength
    }

    private var cleanedText: String {
        message.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
