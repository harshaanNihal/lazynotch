import SwiftUI

/// Computes per-bar grow-in progress (0...1) from the baseline on range/period changes.
struct CostChartSweep: Equatable {
    static let maxStaggerSpread: TimeInterval = 0.08
    static let maxStepDelay: TimeInterval = 0.02
    static let springResponse: TimeInterval = 0.32

    let id: UUID
    let range: CostRange
    let startDate: Date

    init(id: UUID = UUID(), range: CostRange, startDate: Date) {
        self.id = id
        self.range = range
        self.startDate = startDate
    }

    static func supportsSweep(style: MotionStyle, reduceMotion: Bool) -> Bool {
        Motion.select(style, reduceMotion: reduceMotion) != nil
    }

    static func stepDelay(barCount: Int) -> TimeInterval {
        guard barCount > 1 else { return 0 }
        return min(maxStepDelay, maxStaggerSpread / Double(barCount - 1))
    }

    static func delay(at index: Int, barCount: Int) -> TimeInterval {
        guard index > 0, barCount > 1 else { return 0 }
        return Double(min(index, barCount - 1)) * stepDelay(barCount: barCount)
    }

    static func totalDuration(barCount: Int) -> TimeInterval {
        delay(at: max(0, barCount - 1), barCount: barCount) + springResponse
    }

    func progress(
        at index: Int,
        barCount: Int,
        date: Date,
        motionStyle: MotionStyle,
        reduceMotion: Bool
    ) -> Double {
        guard Self.supportsSweep(style: motionStyle, reduceMotion: reduceMotion) else {
            return 1
        }
        let elapsedSinceStart = date.timeIntervalSince(startDate)
        if elapsedSinceStart >= Self.totalDuration(barCount: barCount) {
            return 1
        }
        let barElapsed = elapsedSinceStart - Self.delay(at: index, barCount: barCount)
        guard barElapsed > 0 else { return 0 }
        let dampingRatio: Double = motionStyle == .lively ? 0.82 : 1.0
        let spring = Spring(response: Self.springResponse, dampingRatio: dampingRatio)
        return max(0, spring.value(target: 1.0, time: barElapsed))
    }

    static func progress(
        at index: Int,
        barCount: Int,
        currentRange: CostRange,
        settledRange: CostRange?,
        activeSweep: CostChartSweep?,
        date: Date,
        motionStyle: MotionStyle,
        reduceMotion: Bool
    ) -> Double {
        guard supportsSweep(style: motionStyle, reduceMotion: reduceMotion) else {
            return 1
        }
        if let activeSweep, activeSweep.range == currentRange {
            return activeSweep.progress(
                at: index,
                barCount: barCount,
                date: date,
                motionStyle: motionStyle,
                reduceMotion: reduceMotion
            )
        }
        if let settledRange, settledRange != currentRange {
            // Range changed on this render pass; hold at baseline until onChange starts the sweep.
            return 0
        }
        return 1
    }
}
