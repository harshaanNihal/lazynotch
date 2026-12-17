import SwiftUI

/// The two ear text lines. They sit in the width the shape gains, clear of the creature and ring. While an agent really waits
/// the count and ring already speak for the right ear, so only the name line shows, on the left.
struct EarReadoutOverlay: View {
    let readout: EarReadout
    let showsAsk: Bool
    let nameOnly: Bool
    let growthLeft: CGFloat
    let growthRight: CGFloat
    let reserveLeft: CGFloat
    let reserveRight: CGFloat
    /// How far the status word steps back toward the ring, so it keeps the percentage's gap.
    var statusPull: CGFloat = 0
    let height: CGFloat
    let onOpen: (String) -> Void

    var body: some View {
        let palette = ThemeStore.shared.resolved.palette
        let status = EarLayout.statusLine(readout, showingAsk: showsAsk)
        HStack(spacing: 0) {
            earLine(readout.name, color: readout.nameColor(palette), width: growthLeft, reserve: reserveLeft, isStatus: false)
            Spacer(minLength: 0)
            if !nameOnly {
                earLine(status, color: earStatusColor(readout.status), width: growthRight, reserve: reserveRight, isStatus: true, isNeedsYou: readout.status == .needsYou)
            }
        }
        .frame(height: height)
        .transition(.opacity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(nameOnly ? "\(readout.name), \(EarLayout.statusWord(readout.status))" : "\(readout.name), \(status)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onOpen(readout.sessionId) }
    }

    /// The name hugs the creature's side and the status the ring's, 8pt off each, so the words stay next to their icons;
    /// `reserve` is what a count or the roll call already holds on that side.
    private func earLine(_ text: String, color: Color, width: CGFloat, reserve: CGFloat, isStatus: Bool, isNeedsYou: Bool = false) -> some View {
        Text(verbatim: text)
            .earText(isStatus: isStatus, isNeedsYou: isNeedsYou)
            .foregroundColor(color)
            .contentTransition(.opacity)
            .lineLimit(1)
            // A project name survives losing its middle; the status line or the ask reads from its start.
            .truncationMode(isStatus ? .tail : .middle)
            .padding(.leading, isStatus ? EarLayout.innerInset + reserve : EarLayout.outerInset)
            .padding(.trailing, isStatus ? EarLayout.outerInset : EarLayout.innerInset + reserve)
            .frame(width: width, alignment: isStatus ? .leading : .trailing)
            .offset(x: isStatus ? -statusPull : 0)
            .contentShape(Rectangle())
            .onTapGesture { onOpen(readout.sessionId) }
    }

    private func earStatusColor(_ status: EarReadout.Status) -> Color {
        let palette = ThemeStore.shared.resolved.palette
        switch status {
        case .needsYou: return palette.bandNeedsYou
        case .done, .quiet: return palette.bandInkSecondary
        case .failed: return palette.bandFault
        }
    }
}
