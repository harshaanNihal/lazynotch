import SwiftUI
import Testing
@testable import lazynotch

/// The glow must reach zero before the frame, window or mask that bounds it, so nothing shows a cut.
@MainActor
struct GlowExtentTests {
    @Test func wakeGlowFadesToClearAtEveryFrameEdge() {
        let stops = NotchWakeGlow<Rectangle>.fadeStops(width: 300, bleed: NotchWakeGlow<Rectangle>.bleed)
        #expect(stops.first?.location == 0)
        #expect(stops.last?.location == 1)
        #expect(stops.first?.color == .clear)
        #expect(stops.last?.color == .clear)
        // Opaque exactly where the band's own edge sits, one bleed in from each side.
        let edge = NotchWakeGlow<Rectangle>.bleed / 300
        #expect(stops[1].location == edge)
        #expect(abs(stops[2].location - (1 - edge)) < 1e-9)
    }

    @Test func wakeGlowFadeIsSymmetric() {
        let stops = NotchWakeGlow<Rectangle>.fadeStops(width: 241.5, bleed: 26)
        #expect(abs(stops[1].location - (1 - stops[2].location)) < 1e-9)
    }

    @Test func leakSidesKeepAnEmphasisButNeverVanish() {
        let left = NotchNeedsYouLeak.sideWeights(.left)
        let right = NotchNeedsYouLeak.sideWeights(.right)
        let both = NotchNeedsYouLeak.sideWeights(.both)
        #expect(left.left > left.right && right.right > right.left)
        #expect(left.left == right.right && left.right == right.left)
        #expect(both.left == both.right)
        #expect(left.right >= 0.5)
    }

    @Test func overflowMaskOpensAnEdgeWithNothingHiddenAndFadesToClearOutside() {
        let open = FlockStrip.maskStops(width: 300, bleed: 40, fade: 14, canScrollLeft: false, canScrollRight: false)
        #expect(open.first?.color == .clear && open.last?.color == .clear)
        // The viewport edge itself is lit, so the glow isn't cut there.
        #expect(open[1].color == .black && open[4].color == .black)
        let scrolling = FlockStrip.maskStops(width: 300, bleed: 40, fade: 14, canScrollLeft: true, canScrollRight: true)
        #expect(scrolling[1].color == .clear && scrolling[4].color == .clear)
        for stops in [open, scrolling] {
            #expect(zip(stops, stops.dropFirst()).allSatisfy { $0.location <= $1.location })
        }
    }
}
