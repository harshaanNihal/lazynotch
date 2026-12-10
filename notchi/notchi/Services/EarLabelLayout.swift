import AppKit
import SwiftUI

/// Width for the labels beside the closed notch's icons: the needs-you count next to its mascot and the percentage next
/// to the usage ring. Every width is measured here, heavier than it is drawn, so the drawn text never clips.
extension EarLayout {
    static let labelGap: CGFloat = 3
    static let labelEdgeInset: CGFloat = 6
    static let maxLabelGrowth: CGFloat = 24
    /// The size the ear readouts and count are drawn at: between the caption (10) and label (11) roles, measured in `EarLayout.font`.
    static let textSize: CGFloat = 10.5
    static let countSize: CGFloat = textSize
    /// Caption size, the type floor. At this size the percentage still fits within `maxLabelGrowth` (EarLabelLayoutTests).
    static let percentSize: CGFloat = 10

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

    /// How far an icon's outer edge sits from the black's outer edge. The drawn black reaches `closedBottom` past the slots'
    /// layout, which starts `(sideWidth - closedTop) / 2` outside the notch edge, so a slot's centre is `closedTop / 2`
    /// inside it and the icon sits `iconOffset` outward of that centre.
    static func outerRoom(sideWidth: CGFloat, closedTop: CGFloat, closedBottom: CGFloat, iconOffset: CGFloat, iconHalf: CGFloat) -> CGFloat {
        let earVisible = (sideWidth - closedTop) / 2 + closedBottom
        return earVisible - (iconOffset - closedTop / 2 + iconHalf)
    }

    /// The mascot steps outward by this much so its count can take the spot it left.
    @MainActor
    static func countShift(_ count: Int) -> CGFloat { labelWidth(String(count), size: countSize) + labelGap }

    /// Width each side must gain, beyond what the ears already have, to hold what the given labels need. Zero when nothing is shown.
    @MainActor
    static func labelGrowth(
        count: Int?, percent: Int?, sideWidth: CGFloat, closedTop: CGFloat, closedBottom: CGFloat,
        spriteOffset: CGFloat, ringOffset: CGFloat, ringHalf: CGFloat
    ) -> CGFloat {
        var growth: CGFloat = 0
        if let count {
            let room = outerRoom(sideWidth: sideWidth, closedTop: closedTop, closedBottom: closedBottom, iconOffset: spriteOffset, iconHalf: 7.5)
            growth = max(growth, countShift(count) + labelEdgeInset - room)
        }
        if let percent {
            let room = outerRoom(sideWidth: sideWidth, closedTop: closedTop, closedBottom: closedBottom, iconOffset: ringOffset, iconHalf: ringHalf)
            growth = max(growth, labelGap + labelWidth(percentText(percent), size: percentSize) + labelEdgeInset - room)
        }
        return min(maxLabelGrowth, max(0, ceil(growth)))
    }
}
