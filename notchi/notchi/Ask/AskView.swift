import SwiftUI

struct AskView: View {
    @Bindable private var store = AskStore.shared
    @FocusState private var isInstructionFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            AskSourceCard(store: store)
            AskActionChips(store: store)
            instructionField
            AskResultArea(store: store)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .onAppear(perform: focusInstruction)
        .onChange(of: store.focusRequest, focusInstruction)
    }

    // Deferred a turn, as focus set while the page is still being inserted doesn't stick.
    private func focusInstruction() {
        Task { @MainActor in
            isInstructionFocused = true
        }
    }

    private var instructionField: some View {
        HStack(spacing: 8) {
            Image(systemName: "sparkles")
                .panelIcon(size: 11, weight: .medium)
                .foregroundColor(TerminalColors.dimmedText)

            TextField(
                "",
                text: $store.instruction,
                prompt: Text("Tell Claude what to do…").foregroundColor(TerminalColors.dimmedText)
            )
            .textFieldStyle(.plain)
            .panelFont(size: 12)
            .foregroundColor(TerminalColors.primaryText)
            .focused($isInstructionFocused)
            .onSubmit(store.runCustom)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(TerminalColors.subtleBackground))
    }
}

// MARK: - Source

private struct AskSourceCard: View {
    // Enough for the preview's few lines without laying out a 20k-character string.
    private static let previewLength = 600

    let store: AskStore

    var body: some View {
        if store.sourceText.isEmpty {
            PanelPillButton(title: "Paste clipboard", systemImage: "doc.on.clipboard", action: store.loadClipboard)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text("Source")
                        .panelFont(size: 11, weight: .semibold)
                        .foregroundColor(TerminalColors.secondaryText)
                    Text("^[\(store.sourceText.count) character](inflect: true)")
                        .panelFont(size: 10, transform: { $0.monospacedDigit() })
                        .foregroundColor(TerminalColors.dimmedText)
                    Spacer(minLength: 0)
                    Button(action: store.clearSource) {
                        Image(systemName: "xmark")
                            .panelIcon(size: 9, weight: .bold)
                            .foregroundColor(TerminalColors.dimmedText)
                            .frame(width: 16, height: 16)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help(String(localized: "Clear source"))
                    .accessibilityLabel(String(localized: "Clear source"))
                }

                Text(String(store.sourceText.prefix(Self.previewLength)))
                    .panelFont(size: 12)
                    .foregroundColor(TerminalColors.secondaryText)
                    // Shrinks once there's a result, which needs the room more.
                    .lineLimit(store.phase == .idle ? 4 : 2)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 8).fill(TerminalColors.subtleBackground))
        }
    }
}

// MARK: - Actions

private struct AskActionChips: View {
    let store: AskStore

    var body: some View {
        let isEnabled = !store.sourceText.isEmpty
        AskFlowLayout(spacing: 5) {
            ForEach(AskAction.allCases) { action in
                AskChip(title: action.title) { store.run(action: action) }
            }
        }
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
    }
}

private struct AskChip: View {
    let title: String
    let action: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        Button(action: action) {
            Text(title)
                .panelFont(size: 11, weight: .medium)
                .foregroundColor(isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                .lineLimit(1)
                .padding(.horizontal, 7)
                .frame(height: 22 * panelScale)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(isHovered ? TerminalColors.hoverBackground : TerminalColors.subtleBackground)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

/// Lays chips out left to right, wrapping onto a new row when the next one doesn't fit.
private struct AskFlowLayout: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, maxWidth: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let frames = arrange(subviews, maxWidth: bounds.width).frames
        for (subview, frame) in zip(subviews, frames) {
            subview.place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func arrange(_ subviews: Subviews, maxWidth: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var origin = CGPoint.zero
        var rowHeight: CGFloat = 0
        var width: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if origin.x > 0, origin.x + size.width > maxWidth {
                origin.x = 0
                origin.y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: origin, size: size))
            width = max(width, origin.x + size.width)
            origin.x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (frames, CGSize(width: width, height: origin.y + rowHeight))
    }
}

// MARK: - Result

private struct AskResultArea: View {
    let store: AskStore

    var body: some View {
        switch store.phase {
        case .idle:
            EmptyView()
        case .running:
            HStack(spacing: 8) {
                ProcessingSpinner()
                Text("Asking Claude…")
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                Spacer(minLength: 0)
                PanelPillButton(title: "Cancel", systemImage: "xmark", action: store.cancel)
            }
            .padding(.horizontal, 4)
        case .done(let text):
            VStack(alignment: .leading, spacing: 8) {
                resultText(text, color: TerminalColors.primaryText)
                HStack(spacing: 8) {
                    PanelPillButton(
                        title: store.isShowingCopied ? "Copied" : "Copy",
                        systemImage: store.isShowingCopied ? "checkmark" : "doc.on.doc",
                        action: store.copyResult
                    )
                    PanelPillButton(
                        title: "Use as source",
                        systemImage: "arrow.uturn.up",
                        action: store.useResultAsSource
                    )
                    Spacer(minLength: 0)
                }
            }
        case .failed(let message):
            resultText(message, color: TerminalColors.red)
        }
    }

    private func resultText(_ text: String, color: Color) -> some View {
        ScrollView {
            Text(text)
                .panelFont(size: 12)
                .foregroundColor(color)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
        }
        .scrollIndicators(.never)
        .background(RoundedRectangle(cornerRadius: 8).fill(TerminalColors.subtleBackground))
    }
}
