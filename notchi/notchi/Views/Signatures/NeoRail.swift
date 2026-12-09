import SwiftUI

struct NeoRailFeedEntry: Equatable, Sendable {
    let id: String
    let timestamp: Date
    let isFinished: Bool
}

struct NeoRailPosition: Equatable, Sendable {
    let hasPrevious: Bool
    let hasNext: Bool
    let isPreviousFinished: Bool

    static let standalone = NeoRailPosition(hasPrevious: false, hasNext: false, isPreviousFinished: false)
}

/// Neo Mirai's feed rail constants, position lookup, and Reduce Motion / Still timing predicates.
enum NeoRail {
    nonisolated static let gutterWidth: CGFloat = 7
    nonisolated static let spineX: CGFloat = 3.5
    nonisolated static let spacing: CGFloat = 6
    nonisolated static let spineWidth: CGFloat = 0.75
    nonisolated static let ringSize: CGFloat = 5
    nonisolated static let ringStrokeWidth: CGFloat = 1.25
    nonisolated static let markerClearance: CGFloat = 4.25
    nonisolated static let openRingFraction: CGFloat = 0.75
    nonisolated static let ringCloseDuration: TimeInterval = 0.22
    nonisolated static let coordinateSpaceName = "neo-rail-row"

    @MainActor
    static var isEnabled: Bool {
        ThemeStore.shared.resolved.packId == ThemePack.neoMirai.id
    }

    nonisolated static func animates(motion: MotionStyle, reduceMotion: Bool, isAnimationPaused: Bool) -> Bool {
        !reduceMotion && !isAnimationPaused && motion != .still
    }

    nonisolated static func ringCloseAnimation(
        motion: MotionStyle,
        reduceMotion: Bool,
        isAnimationPaused: Bool
    ) -> Animation? {
        guard animates(motion: motion, reduceMotion: reduceMotion, isAnimationPaused: isAnimationPaused) else {
            return nil
        }
        return .timingCurve(0.3, 0.7, 0.3, 1.0, duration: ringCloseDuration)
    }

    nonisolated static func spineAnimation(
        motion: MotionStyle,
        reduceMotion: Bool,
        isAnimationPaused: Bool
    ) -> Animation? {
        Motion.select(motion, reduceMotion: reduceMotion || isAnimationPaused)
    }

    nonisolated static func crossAnimation(
        motion: MotionStyle,
        reduceMotion: Bool,
        isAnimationPaused: Bool
    ) -> Animation? {
        let shouldReduce = !animates(motion: motion, reduceMotion: reduceMotion, isAnimationPaused: isAnimationPaused)
        return ToolStatusMark.drawInAnimation(reduceMotion: shouldReduce)
    }

    nonisolated static func ringTrimEnd(closureProgress: CGFloat) -> CGFloat {
        let clamped = min(max(closureProgress, 0), 1)
        return openRingFraction + (1 - openRingFraction) * clamped
    }

    nonisolated static func shouldShowUpperSegment(position: NeoRailPosition) -> Bool {
        position.hasPrevious && position.isPreviousFinished
    }

    nonisolated static func shouldShowLowerSegment(position: NeoRailPosition, isFinished: Bool) -> Bool {
        position.hasNext && isFinished
    }

    /// Each entry's place in the feed, ordered by time.
    nonisolated static func positions(in entries: [NeoRailFeedEntry]) -> [String: NeoRailPosition] {
        let sorted = entries.sorted { $0.timestamp < $1.timestamp }
        var result: [String: NeoRailPosition] = [:]
        for (index, entry) in sorted.enumerated() {
            result[entry.id] = NeoRailPosition(
                hasPrevious: index > 0,
                hasNext: index < sorted.count - 1,
                isPreviousFinished: index > 0 ? sorted[index - 1].isFinished : false
            )
        }
        return result
    }

    nonisolated static func position(for itemId: String, in entries: [NeoRailFeedEntry]) -> NeoRailPosition? {
        positions(in: entries)[itemId]
    }
}

/// Ring/cross marker on Neo Mirai's vertical feed spine.
struct NeoRailMarker: View {
    let status: ToolStatus
    let aliveColor: Color
    let faultColor: Color

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @State private var ringClosure: CGFloat
    @State private var crossProgress: CGFloat

    init(status: ToolStatus, aliveColor: Color, faultColor: Color) {
        self.status = status
        self.aliveColor = aliveColor
        self.faultColor = faultColor
        _ringClosure = State(initialValue: status == .success ? 1 : 0)
        _crossProgress = State(initialValue: status == .error ? 1 : 0)
    }

    var body: some View {
        Group {
            if status == .error {
                CrossShape()
                    .trim(from: 0, to: crossProgress)
                    .stroke(faultColor, style: ToolStatusMark.strokeStyle)
                    .frame(width: 7, height: 7)
            } else {
                Circle()
                    .trim(from: 0, to: NeoRail.ringTrimEnd(closureProgress: ringClosure))
                    .stroke(aliveColor, style: StrokeStyle(lineWidth: NeoRail.ringStrokeWidth, lineCap: .round))
                    .rotationEffect(.degrees(-45))
                    .frame(width: NeoRail.ringSize, height: NeoRail.ringSize)
            }
        }
        .frame(width: NeoRail.gutterWidth, height: NeoRail.gutterWidth)
        .onChange(of: status) { _, newStatus in
            let motion = ThemeStore.shared.resolved.motion
            switch newStatus {
            case .running:
                ringClosure = 0
                crossProgress = 0
            case .success:
                crossProgress = 0
                ringClosure = 0
                withAnimation(NeoRail.ringCloseAnimation(
                    motion: motion,
                    reduceMotion: reduceMotion,
                    isAnimationPaused: isAnimationPaused
                )) {
                    ringClosure = 1
                }
            case .error:
                ringClosure = 0
                crossProgress = 0
                withAnimation(NeoRail.crossAnimation(
                    motion: motion,
                    reduceMotion: reduceMotion,
                    isAnimationPaused: isAnimationPaused
                )) {
                    crossProgress = 1
                }
            }
        }
    }
}

/// Per-row spine segments in a fixed leading gutter so adjacent rows join seamlessly without parent geometry.
struct NeoRailSpine: View {
    let markerCenterY: CGFloat
    let hasPrevious: Bool
    let hasNext: Bool
    let upperProgress: CGFloat
    let lowerProgress: CGFloat
    let markerClearance: CGFloat
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height
            let topEnd = max(0, min(height, markerCenterY - markerClearance))
            let bottomStart = max(0, min(height, markerCenterY + markerClearance))
            let stroke = StrokeStyle(lineWidth: NeoRail.spineWidth, lineCap: .butt)

            ZStack {
                if hasPrevious, topEnd > 0 {
                    Path { path in
                        path.move(to: CGPoint(x: NeoRail.spineX, y: 0))
                        path.addLine(to: CGPoint(x: NeoRail.spineX, y: topEnd))
                    }
                    .trim(from: 0, to: min(max(upperProgress, 0), 1))
                    .stroke(color, style: stroke)
                }

                if hasNext, bottomStart < height {
                    Path { path in
                        path.move(to: CGPoint(x: NeoRail.spineX, y: bottomStart))
                        path.addLine(to: CGPoint(x: NeoRail.spineX, y: height))
                    }
                    .trim(from: 0, to: min(max(lowerProgress, 0), 1))
                    .stroke(color, style: stroke)
                }
            }
        }
        .frame(width: NeoRail.gutterWidth)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct NeoRailSpineModifier: ViewModifier {
    let position: NeoRailPosition
    let isFinished: Bool
    let markerClearance: CGFloat
    let markerCenterY: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isAnimationPaused) private var isAnimationPaused
    @State private var upperProgress: CGFloat
    @State private var lowerProgress: CGFloat

    init(
        position: NeoRailPosition,
        isFinished: Bool,
        markerClearance: CGFloat,
        markerCenterY: CGFloat
    ) {
        self.position = position
        self.isFinished = isFinished
        self.markerClearance = markerClearance
        self.markerCenterY = markerCenterY
        _upperProgress = State(initialValue: NeoRail.shouldShowUpperSegment(position: position) ? 1 : 0)
        _lowerProgress = State(initialValue: NeoRail.shouldShowLowerSegment(position: position, isFinished: isFinished) ? 1 : 0)
    }

    func body(content: Content) -> some View {
        content
            .coordinateSpace(name: NeoRail.coordinateSpaceName)
            .background(alignment: .leading) {
                NeoRailSpine(
                    markerCenterY: markerCenterY,
                    hasPrevious: position.hasPrevious,
                    hasNext: position.hasNext,
                    upperProgress: upperProgress,
                    lowerProgress: lowerProgress,
                    markerClearance: markerClearance,
                    color: NightPalette.slate
                )
            }
            .onChange(of: position) { _, newPosition in
                syncSegments(position: newPosition, isFinished: isFinished)
            }
            .onChange(of: isFinished) { _, newFinished in
                syncSegments(position: position, isFinished: newFinished)
            }
    }

    private func syncSegments(position: NeoRailPosition, isFinished: Bool) {
        let animation = NeoRail.spineAnimation(
            motion: ThemeStore.shared.resolved.motion,
            reduceMotion: reduceMotion,
            isAnimationPaused: isAnimationPaused
        )

        let showUpper = NeoRail.shouldShowUpperSegment(position: position)
        if showUpper && upperProgress < 1 {
            withAnimation(animation) { upperProgress = 1 }
        } else if !showUpper && upperProgress != 0 {
            upperProgress = 0
        }

        let showLower = NeoRail.shouldShowLowerSegment(position: position, isFinished: isFinished)
        if showLower && lowerProgress < 1 {
            withAnimation(animation) { lowerProgress = 1 }
        } else if !showLower && lowerProgress != 0 {
            lowerProgress = 0
        }
    }
}

extension View {
    /// Joins the row to Neo Mirai's spine; a nil position (any other pack) leaves it as it is.
    @ViewBuilder
    func neoRailRow(
        position: NeoRailPosition?,
        isFinished: Bool,
        markerClearance: CGFloat,
        markerCenterY: CGFloat
    ) -> some View {
        if let position {
            modifier(NeoRailSpineModifier(
                position: position,
                isFinished: isFinished,
                markerClearance: markerClearance,
                markerCenterY: markerCenterY
            ))
        } else {
            self
        }
    }

    func trackNeoRailMarkerCenter(_ markerCenterY: Binding<CGFloat>) -> some View {
        onGeometryChange(for: CGFloat.self) { proxy in
            proxy.frame(in: .named(NeoRail.coordinateSpaceName)).midY
        } action: { midY in
            if abs(markerCenterY.wrappedValue - midY) > 0.1 {
                markerCenterY.wrappedValue = midY
            }
        }
    }
}
