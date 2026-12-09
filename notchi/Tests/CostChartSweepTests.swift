import XCTest
@testable import notchi

@MainActor
final class CostChartSweepTests: XCTestCase {
    func testBarsSweepLeftToRightWithinBudgetAndSnapUnderReduceMotionOrDataRefresh() {
        for count in [7, 30, 90] {
            XCTAssertLessThanOrEqual(CostChartSweep.totalDuration(barCount: count), 0.41)
        }

        let start = Date(timeIntervalSince1970: 1_000)
        let sweep = CostChartSweep(range: .last7, startDate: start, style: .lively)
        let midSweep = start.addingTimeInterval(0.06)

        let leftProgress = CostChartSweep.progress(
            at: 0,
            barCount: 7,
            currentRange: .last7,
            settledRange: .last7,
            activeSweep: sweep,
            date: midSweep,
            motionStyle: .lively,
            reduceMotion: false
        )
        let rightProgress = CostChartSweep.progress(
            at: 6,
            barCount: 7,
            currentRange: .last7,
            settledRange: .last7,
            activeSweep: sweep,
            date: midSweep,
            motionStyle: .lively,
            reduceMotion: false
        )
        XCTAssertGreaterThan(leftProgress, 0)
        XCTAssertEqual(rightProgress, 0)

        // Periodic refresh without a range change stays settled at 1.
        XCTAssertEqual(
            CostChartSweep.progress(
                at: 3,
                barCount: 7,
                currentRange: .last7,
                settledRange: .last7,
                activeSweep: nil,
                date: midSweep,
                motionStyle: .lively,
                reduceMotion: false
            ),
            1
        )

        // Pending range transition holds at baseline until the sweep starts.
        XCTAssertEqual(
            CostChartSweep.progress(
                at: 3,
                barCount: 7,
                currentRange: .last7,
                settledRange: .last30,
                activeSweep: nil,
                date: midSweep,
                motionStyle: .lively,
                reduceMotion: false
            ),
            0
        )

        // Reduce Motion and .still snap immediately with no stagger.
        XCTAssertEqual(
            CostChartSweep.progress(
                at: 6,
                barCount: 7,
                currentRange: .last7,
                settledRange: .last7,
                activeSweep: sweep,
                date: midSweep,
                motionStyle: .lively,
                reduceMotion: true
            ),
            1
        )
        XCTAssertEqual(
            CostChartSweep.progress(
                at: 6,
                barCount: 7,
                currentRange: .last7,
                settledRange: .last7,
                activeSweep: sweep,
                date: midSweep,
                motionStyle: .still,
                reduceMotion: false
            ),
            1
        )
    }

    func testArrowStepsStartAtTheLatestDayAndStopAtTheEnds() {
        XCTAssertEqual(CostDashboardView.steppedIndex(from: nil, by: -1, count: 7), 6)
        XCTAssertEqual(CostDashboardView.steppedIndex(from: 3, by: -1, count: 7), 2)
        XCTAssertEqual(CostDashboardView.steppedIndex(from: 0, by: -1, count: 7), 0)
        XCTAssertEqual(CostDashboardView.steppedIndex(from: 6, by: 1, count: 7), 6)
        XCTAssertNil(CostDashboardView.steppedIndex(from: nil, by: 1, count: 0))
    }
}
