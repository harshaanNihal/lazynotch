import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

/// The packs' own Fleet homes: who leads, what the panel's box does, what the limits card shows.
@MainActor
final class CardLayoutTests: XCTestCase {
    private func member(_ id: String, _ mood: PetMood, unseen: UnseenFinish? = nil) -> FlockMember {
        FlockMember(id: id, title: id, mood: mood, startedAt: nil, unseen: unseen)
    }

    private func window(_ source: AgentProvider, weekly: Bool, _ percent: Double) -> UsageWindow {
        UsageWindow(source: source, title: weekly ? "Weekly" : "Session", isWeekly: weekly, period: QuotaPeriod(utilization: percent, resetsAt: nil), isStale: false)
    }

    func testTheMostUrgentAgentLeads() {
        let all = [
            member("asleep", .asleep), member("working", .working), member("finished", .idle, unseen: .finished),
            member("failed", .idle, unseen: .failed), member("waiting", .needsYou), member("waiting-2", .needsYou),
        ]
        var left = all
        for expected in ["waiting", "waiting-2", "failed", "finished", "working", "asleep"] {
            XCTAssertEqual(HomeFocus().lead(of: left)?.id, expected)
            left.removeAll { $0.id == expected }
        }
        XCTAssertNil(HomeFocus().lead(of: []))
    }

    func testAPickHoldsUntilAnotherAgentStartsWaiting() {
        var focus = HomeFocus()
        focus.pick("b", waiting: ["a"])
        XCTAssertEqual(focus.lead(of: [member("a", .needsYou), member("b", .working)])?.id, "b")
        XCTAssertEqual(focus.lead(of: [member("a", .needsYou), member("b", .working), member("c", .needsYou)])?.id, "a")
        // A picked agent that is gone hands the card back.
        XCTAssertEqual(focus.lead(of: [member("a", .working)])?.id, "a")
    }

    func testTheHomeBoxFollowsItsContentUpToTheStandardHeight() {
        XCTAssertEqual(PanelBox.standard.width, NotchConstants.expandedPanelContentWidth)
        XCTAssertEqual(PanelBox.home(width: 580, notchHeight: 32, contentHeight: 200), PanelBox(width: 580, height: 232))
        XCTAssertEqual(PanelBox.home(width: 580, notchHeight: 32, contentHeight: 2000).height, PanelBox.standard.height)
        for scale in [1, 1.25] as [CGFloat] {
            for size in PanelSize.allCases {
                XCTAssertLessThan(NotchConstants.panelSize(scale: scale, box: PanelBox(width: size.width, height: 300)).width, 1280)
            }
        }
    }

    func testSizeIsTheLayoutsOwnUntilTheUserPicksOneAndThenStays() {
        XCTAssertEqual(ResolvedTheme.resolve(pack: .night, overrides: ThemeOverrides()).size, .expanded)
        XCTAssertEqual(ResolvedTheme.resolve(pack: .clawdius, overrides: ThemeOverrides()).size, .large)
        var classic = ThemeOverrides()
        classic.layout = .standard
        XCTAssertEqual(ResolvedTheme.resolve(pack: .night, overrides: classic).size, .normal)

        let store = ThemeStore.shared
        let before = store.snapshot
        defer { store.restore(before) }
        store.size = .normal
        store.apply(ThemeSelection(packId: ThemePack.clawdius.id, overrides: ThemeOverrides()))
        XCTAssertEqual(store.resolved.size, .normal, "a picked size stays when the theme changes")
        store.size = nil
        XCTAssertEqual(store.resolved.size, .large)
    }

    func testASavedThemeBringsItsSizeAndAnOldOneLeavesItAlone() throws {
        let store = ThemeStore.shared
        let before = store.snapshot
        defer { store.restore(before) }
        store.size = .large
        store.apply(ThemeMix(id: "mix-new", name: "New", packId: "night", overrides: ThemeOverrides(), mascots: nil, size: .normal))
        XCTAssertEqual(store.resolved.size, .normal)
        let old = try JSONDecoder().decode(ThemeMix.self, from: Data(#"{"id":"mix-old","name":"Old","packId":"fern","overrides":{}}"#.utf8))
        store.size = .large
        store.apply(old)
        XCTAssertEqual(store.resolved.size, .large)
    }

    func testStepsStopAtTheEnds() {
        XCTAssertNil(PanelSize.normal.stepped(-1))
        XCTAssertEqual(PanelSize.normal.stepped(1), .expanded)
        XCTAssertEqual(PanelSize.expanded.stepped(1), .large)
        XCTAssertNil(PanelSize.large.stepped(1))
    }

    func testAChangeOfBoxKeepsTheTopCentre() {
        let manager = NotchPanelManager.shared
        let before = manager.dockedPanelRect
        defer { manager.setPanelBox(.standard) }
        manager.setPanelBox(PanelBox(width: 780, height: 260))
        XCTAssertEqual(manager.dockedPanelRect.midX, before.midX, accuracy: 0.5)
        XCTAssertEqual(manager.dockedPanelRect.maxY, before.maxY, accuracy: 0.5)
        XCTAssertEqual(manager.dockedPanelRect.width, NotchConstants.panelSize(scale: manager.panelScale, box: manager.panelBox).width, accuracy: 0.5)
    }

    func testLimitsShowTheAgentsOwnWindowsElseTheFullest() {
        let windows = [window(.claude, weekly: true, 40), window(.claude, weekly: false, 10), window(.codex, weekly: false, 80)]
        XCTAssertEqual(LimitsCard.shown(windows, provider: .claude).map(\.percentage), [10, 40])
        XCTAssertEqual(LimitsCard.shown(windows, provider: .codex).map(\.percentage), [80])
        XCTAssertEqual(LimitsCard.shown(windows, provider: .devin).map(\.percentage), [80])
        XCTAssertTrue(LimitsCard.shown([], provider: .claude).isEmpty)
        let secondAccount = windows + [window(.claude, weekly: true, 95), window(.claude, weekly: false, 5)]
        XCTAssertEqual(LimitsCard.shown(secondAccount, provider: .claude).map(\.percentage), [10, 95], "the fullest of each, over every account")
    }

    func testTheOtherAgentsTakeTheRightEarOnlyUntilTheUserChooses() {
        XCTAssertEqual(NotchSlotContent.right(nil, showsOthers: true), .others)
        XCTAssertEqual(NotchSlotContent.right(nil, showsOthers: false), .ring)
        XCTAssertEqual(NotchSlotContent.right("ring", showsOthers: true), .ring)
    }

    /// Cards on every theme must not switch on what only three of them brought.
    func testOnlyTheThreeThemesChangeTheEarAndDropAlertCards() {
        XCTAssertEqual(ThemePack.allPacks.filter(\.dropsAlertCards).map(\.id).sorted(), ["clawdius", "clawdius-light", "omarchy"])
        XCTAssertEqual(ThemePack.allPacks.filter(\.showsOthersInEar).map(\.id), ["omarchy"])
    }

    func testTheLookIsKeptOnlyWhereItMeansSomething() {
        var overrides = ThemeOverrides()
        overrides.look = .dense
        XCTAssertEqual(overrides.normalized(for: .clawdius).look, .dense)
        XCTAssertNil(overrides.normalized(for: .night).look)
        XCTAssertEqual(ResolvedTheme.resolve(pack: .clawdius, overrides: overrides, increaseContrast: false).look, .dense)
        XCTAssertEqual(PanelLook.dense.radius(24), 12)
        XCTAssertEqual(PanelLook.soft.radius(24), 24)
        XCTAssertEqual(PanelLook.dense.space(1), 1)
    }

    func testTimesReadInOneUnit() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        let en = Locale(identifier: "en_US")
        XCTAssertEqual(HomeTime.short(since: now, now: now, locale: en), "1m")
        XCTAssertEqual(HomeTime.short(since: now.addingTimeInterval(-179), now: now, locale: en), "2m")
        XCTAssertEqual(HomeTime.short(since: now.addingTimeInterval(-7300), now: now, locale: en), "2h")
    }

    /// Every ink on every theme's every material, which Mix your own can put together, with and without the card's light, and on a raised row.
    func testInksKeepTheirContrastOnEveryCardMaterial() {
        var weak: Set<String> = []
        for pack in ThemePack.allPacks {
            for layout in [PanelLayout.standard, .focusCard] {
                let p = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(layout: layout)).palette
                if ThemePalette.contrastRatio(p.promptBubbleInk, p.promptBubbleFill) < 4.5 { weak.insert("\(pack.id) \(layout) bubble") }
            }
            for material in CardMaterial.allCases {
                let p = ResolvedTheme.resolve(pack: pack, overrides: ThemeOverrides(material: material)).palette
                for ground in material.grounds(p, isLight: ThemeTwins.isLight(pack)) {
                    let lit = pack.glow == .off ? [] : [p.needsYouFill, p.aliveFill, p.fault].map { ThemePalette.mix(ground, $0, CardSurface.glowOpacity) }
                    for surface in [ground, ThemePalette.mix(ground, p.inkPrimary, CardMaterial.lift)] + lit {
                        for (name, ink) in [("primary", p.inkPrimary), ("secondary", p.inkSecondary), ("dim", p.inkDimText), ("alive", p.aliveInk), ("needsYou", p.needsYouInk), ("fault", p.fault)] {
                            let ratio = ThemePalette.contrastRatio(ink, surface)
                            if ratio < 4.5 { weak.insert("\(pack.id) \(material.rawValue) \(name) \(String(format: "%.2f", ratio))") }
                        }
                    }
                }
            }
        }
        XCTAssertEqual(weak.sorted(), [])
    }
}
