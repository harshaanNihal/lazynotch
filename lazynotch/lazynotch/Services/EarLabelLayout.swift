import AppKit
import SwiftUI

/// Width for the labels beside the closed notch's icons: the needs-you count next to its mascot and the percentage next
/// to the usage ring. Every width is measured here, heavier than it is drawn, so the drawn text never clips.
extension EarLayout {
    static let labelGap: CGFloat = 3
    static let labelEdgeInset: CGFloat = 6
    /// The most one ear grows for its labels and roll call. "100%" beside the ring needs about 33pt to keep `labelEdgeInset` from the drawn edge.
    static let maxLabelGrowth: CGFloat = 40
    /// The agenda and island ear text, shared with the island files, so it stays put.
    static let textSize: CGFloat = 10.5
    /// The label role: what the readout lines are drawn and measured at.
    static let readoutSize: CGFloat = 11
    /// Caption size, the type floor. Count and percentage share it, both semibold and tabular, so they read as siblings across the notch.
    static let percentSize: CGFloat = 10
    static let countSize: CGFloat = percentSize

    /// A slot that draws nothing: no creature to stand in it, no ring to show, and no agenda label.
    static func slotIsEmpty(_ content: NotchSlotContent, hasCreature: Bool, hasRing: Bool) -> Bool {
        switch content {
        case .nothing, .line: true
        case .ring: !hasRing
        case .agenda: false
        // Nobody else is about: the side keeps its width, so agents coming and going never move the notch.
        case .others: false
        case .latest, .claude, .codex, .devin: !hasCreature
        }
    }

    /// Digits are drawn tabular, so every digit is measured as the widest one.
    @MainActor
    static func labelWidth(_ text: String, size: CGFloat) -> CGFloat {
        let font = ThemeStore.shared.resolved.typography.nsFont(size: size, weight: .heavy)
        let tabular = String(text.map { $0.isNumber ? "0" : $0 })
        return ceil((tabular as NSString).size(withAttributes: [.font: font]).width)
    }

    static func percentText(_ percentage: Int) -> String { "\(min(max(percentage, 0), 100))%" }

    /// The readout lines fill the ear's grown width, exactly where the percentage would sit; the two can't share it within
    /// `EarLayout.maxGrowth`, so the percentage steps aside while a readout shows and the ring keeps its place.
    static func visiblePercent(_ percent: Int?, readoutShowing: Bool) -> Int? { readoutShowing ? nil : percent }

    /// How far an icon's outer edge sits from the drawn black's straight side. The black reaches `closedBottom` past the slots'
    /// layout, which starts `(sideWidth - closedTop) / 2` outside the notch edge, but the shape's side sits `closedTop`
    /// inside that frame. A slot's centre is `closedTop / 2` inside the layout and the icon sits `iconOffset` outward of it.
    static func outerRoom(sideWidth: CGFloat, closedTop: CGFloat, closedBottom: CGFloat, iconOffset: CGFloat, iconHalf: CGFloat) -> CGFloat {
        let earVisible = (sideWidth - closedTop) / 2 + closedBottom - closedTop
        return earVisible - (iconOffset - closedTop / 2 + iconHalf)
    }

    /// How far the status word moves back toward the ring so it sits `labelGap` from it, as the percentage does; `room` is the ring's `outerRoom`.
    /// Without it the word starts `innerInset` into the grown black and floats `room + innerInset` from the ring.
    static func statusPull(room: CGFloat) -> CGFloat { max(0, innerInset + room - labelGap) }

    /// The mascot steps outward by this much so its count can take the spot it left.
    @MainActor
    static func countShift(_ count: Int) -> CGFloat { labelWidth(String(count), size: countSize) + labelGap }

    /// Width one side must gain, beyond what the ears already have, to hold the labels it carries. Zero when nothing is shown.
    /// `dotsReach` is how far the roll call's outer end sits from the creature's centre (`RollCallDots.reach`); it stacks
    /// outside the count, while the percentage sits on the ring's own side of the notch.
    @MainActor
    static func labelGrowth(
        count: Int?, percentText: String?, dotsReach: CGFloat = 0, showsOthers: Bool = false, sideWidth: CGFloat, closedTop: CGFloat, closedBottom: CGFloat,
        spriteOffset: CGFloat, ringOffset: CGFloat, ringHalf: CGFloat
    ) -> CGFloat {
        var growth: CGFloat = 0
        if count != nil || dotsReach > 0 {
            let room = outerRoom(sideWidth: sideWidth, closedTop: closedTop, closedBottom: closedBottom, iconOffset: spriteOffset, iconHalf: 7.5)
            let dots = max(0, dotsReach - 7.5)
            growth = max(growth, (count.map(countShift) ?? 0) + dots + labelEdgeInset - room)
        }
        if let percentText {
            let room = outerRoom(sideWidth: sideWidth, closedTop: closedTop, closedBottom: closedBottom, iconOffset: ringOffset, iconHalf: ringHalf)
            growth = max(growth, labelGap + labelWidth(percentText, size: percentSize) + labelEdgeInset - room)
        }
        if showsOthers {
            let room = outerRoom(
                sideWidth: sideWidth, closedTop: closedTop, closedBottom: closedBottom,
                iconOffset: ringOffset + EarAgentGrid.shift, iconHalf: EarAgentGrid.width / 2
            )
            growth = max(growth, labelEdgeInset - room)
        }
        return min(maxLabelGrowth, max(0, ceil(growth)))
    }
}
