//
//  AssistantTextRowView.swift
//  lazynotch
//
//  Displays assistant text messages as bullet-pointed items in the activity panel.
//

import SwiftUI

struct AssistantTextRowView: View {
    let message: AssistantMessage
    /// Where the row sits on Neo Mirai's spine; nil in every other pack.
    let neoRail: NeoRailPosition?
    var onExpansionChange: ((Bool) -> Void)? = nil

    @State private var isExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @State private var markerCenterY: CGFloat = 12.5
    private static let maxDisplayLength = 120

    var body: some View {
        rowContent(isNeoMirai: neoRail != nil)
            .padding(.vertical, 4 * panelScale)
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
            } else {
                Circle()
                    .fill(NightPalette.slate)
                    .frame(width: 5 * panelScale, height: 5 * panelScale)
                    .padding(.top, 6 * panelScale)
                    .accessibilityHidden(true)
            }

            // Swap instantly: both views start with the same text, so the default crossfade shows it doubled.
            if isExpanded {
                MarkdownText(cleanedText)
                    .textSelection(.enabled)
                    .transition(.identity)
            } else {
                inlineMarkdownText
                    .transition(.identity)
            }

            Spacer(minLength: 8 * panelScale)

            if isTruncatable {
                Image(systemName: "chevron.right")
                    .panelIcon(size: 12, weight: .semibold)
                    .foregroundColor(TerminalColors.secondaryText)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
            }
        }
    }

    private var inlineMarkdownText: some View {
        Text(FileChipText.inlineAttributed(truncatedText))
            .panelFont(size: 13)
            .lineSpacing(2)
            .foregroundColor(TerminalColors.primaryText)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
    }

    private var isTruncatable: Bool {
        cleanedText.count > Self.maxDisplayLength || cleanedText.contains("\n")
    }

    private var cleanedText: String {
        message.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var truncatedText: String {
        var text = cleanedText

        // Truncate at first newline if present
        if let newlineIndex = text.firstIndex(of: "\n") {
            text = String(text[..<newlineIndex])
        }

        // Truncate at max length if still too long
        if text.count > Self.maxDisplayLength {
            let index = text.index(text.startIndex, offsetBy: Self.maxDisplayLength)
            text = String(text[..<index]) + "…"
        }

        return text
    }
}
