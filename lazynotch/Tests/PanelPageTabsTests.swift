import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class PanelPageTabsTests: XCTestCase {
    private let allPages: [AuxPage?] = [nil, .planner, .media, .clips, .ask]

    func testTabRowLayoutDescriptorDoesNotDependOnSelectedPage() {
        let baseline = PanelPageTabsLayout.resolve(for: nil)
        XCTAssertEqual(baseline.tabSize, .top)
        XCTAssertEqual(baseline.height, PanelPageTabs.height)
        XCTAssertEqual(baseline.tabFontSize, QuietTabsSize.top.fontSize)
        XCTAssertEqual(baseline.tabSpacing, QuietTabsSize.top.spacing)
        XCTAssertEqual(baseline.tabHorizontalPadding, QuietTabsSize.top.horizontalPadding)
        XCTAssertEqual(baseline.tabVerticalPadding, QuietTabsSize.top.verticalPadding)

        for page in allPages {
            XCTAssertEqual(
                PanelPageTabsLayout.resolve(for: page),
                baseline,
                "Tab row layout must stay identical on \(String(describing: page))"
            )
        }
    }

    func testRenderedTabRowHeightIsIdenticalAcrossEveryPage() {
        for page in allPages {
            for hasHeadline in [false, true] {
                let summary: String? = hasHeadline ? "4 needs you · 1 busy" : nil
                let host = NSHostingView(
                    rootView: PanelPageTabs(
                        selection: page,
                        summary: summary,
                        hasFleetHeadline: hasHeadline,
                        needsYouCount: hasHeadline ? 4 : 0,
                        onSelect: { _ in }
                    )
                    .frame(width: NotchConstants.expandedPanelContentWidth)
                )
                host.layoutSubtreeIfNeeded()
                XCTAssertEqual(
                    host.fittingSize.height,
                    PanelPageTabs.height,
                    "Tab row height jumped on \(String(describing: page)) (hasHeadline=\(hasHeadline))"
                )
            }
        }
    }

    func testTrailingSummaryHidesOnFleetWhenHeadlineShowsAndAppearsElsewhere() {
        let summary = "4 needs you · 1 busy"

        XCTAssertNil(PanelPageTabs.trailingSummary(selection: nil, summary: summary, hasFleetHeadline: true))
        XCTAssertEqual(PanelPageTabs.trailingSummary(selection: nil, summary: summary, hasFleetHeadline: false), summary)

        for page: AuxPage in [.planner, .media, .clips, .ask] {
            XCTAssertEqual(
                PanelPageTabs.trailingSummary(selection: page, summary: summary, hasFleetHeadline: true),
                summary
            )
            XCTAssertNil(PanelPageTabs.trailingSummary(selection: page, summary: nil, hasFleetHeadline: true))
        }
    }

    func testMotionSelectReturnsNilUnderReduceMotionAndStill() {
        XCTAssertNil(Motion.select(.lively, reduceMotion: true))
        XCTAssertNil(Motion.select(.calm, reduceMotion: true))
        XCTAssertNil(Motion.select(.still, reduceMotion: false))
        XCTAssertNil(Motion.select(.still, reduceMotion: true))
        XCTAssertNotNil(Motion.select(.lively, reduceMotion: false))
        XCTAssertNotNil(Motion.select(.calm, reduceMotion: false))
    }

    func testControlNumbersMapToPagesInFixedOrder() {
        let expected: [AuxPage?] = [nil, .planner, .media, .clips, .ask]
        for (index, page) in expected.enumerated() {
            let target = PanelPageTabs.shortcutTarget(number: index + 1, visiblePages: allPages)
            XCTAssertEqual(target, .some(page), "Control-\(index + 1)")
            XCTAssertEqual(PanelPageTabs.shortcutNumber(for: page), index + 1)
        }
        XCTAssertNil(PanelPageTabs.shortcutTarget(number: 0, visiblePages: allPages))
        XCTAssertNil(PanelPageTabs.shortcutTarget(number: 6, visiblePages: allPages))
    }

    func testControlNumberIgnoresAHiddenTabAndKeepsOtherNumbers() {
        let withoutDay: [AuxPage?] = [nil, .media, .clips, .ask]
        XCTAssertNil(PanelPageTabs.shortcutTarget(number: 2, visiblePages: withoutDay))
        XCTAssertEqual(PanelPageTabs.shortcutTarget(number: 3, visiblePages: withoutDay), .some(.media))
    }

    func testArrowsWalkTheVisibleRowAndStopAtTheEnds() {
        let row: [AuxPage?] = [nil, .media, .ask]
        XCTAssertEqual(PanelPageTabs.neighbour(of: nil, step: 1, in: row), .media)
        XCTAssertEqual(PanelPageTabs.neighbour(of: .media, step: 1, in: row), .ask)
        XCTAssertEqual(PanelPageTabs.neighbour(of: .ask, step: 1, in: row), .ask)
        XCTAssertNil(PanelPageTabs.neighbour(of: nil, step: -1, in: row))
        XCTAssertEqual(PanelPageTabs.neighbour(of: .ask, step: -1, in: row), .media)
    }
}
