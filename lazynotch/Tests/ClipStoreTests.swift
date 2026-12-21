import XCTest
@testable import lazynotch

final class ClipStoreTests: XCTestCase {
    func testScreenshotFolderResolvesCustomLocationWithTilde() {
        let folder = ClipStore.screenshotFolder(defaultsLocation: "~/Pictures/Screenshots", home: "/Users/alice")
        XCTAssertEqual(folder, URL(fileURLWithPath: "/Users/alice/Pictures/Screenshots", isDirectory: true))
    }

    func testScreenshotFolderResolvesAbsoluteLocation() {
        let folder = ClipStore.screenshotFolder(defaultsLocation: "/tmp/shots", home: "/Users/alice")
        XCTAssertEqual(folder, URL(fileURLWithPath: "/tmp/shots", isDirectory: true))
    }

    func testScreenshotFolderFallsBackToDesktopWhenMissingOrBlank() {
        let desktop = URL(fileURLWithPath: "/Users/alice/Desktop", isDirectory: true)
        XCTAssertEqual(ClipStore.screenshotFolder(defaultsLocation: nil, home: "/Users/alice"), desktop)
        XCTAssertEqual(ClipStore.screenshotFolder(defaultsLocation: "   \n", home: "/Users/alice"), desktop)
    }

    func testMergedSortsNewestFirstAndDedupesByURL() {
        let t1 = Date(timeIntervalSince1970: 100)
        let t2 = Date(timeIntervalSince1970: 200)
        let t3 = Date(timeIntervalSince1970: 300)
        let urlA = URL(fileURLWithPath: "/tmp/a.png")
        let urlB = URL(fileURLWithPath: "/tmp/b.png")

        let merged = ClipStore.merged(
            found: [
                Clip(url: urlA, name: "a.png", createdAt: t1),
                Clip(url: urlB, name: "b.png", createdAt: t2),
                Clip(url: urlA, name: "a.png", createdAt: t3),
            ],
            hidden: [],
            limit: 12
        )

        XCTAssertEqual(merged.map(\.url), [urlA, urlB])
        XCTAssertEqual(merged.first?.createdAt, t3)
    }

    func testMergedExcludesHiddenAndCapsAtLimit() {
        let base = Date(timeIntervalSince1970: 1000)
        let hiddenURL = URL(fileURLWithPath: "/tmp/shot-14.png")
        let found = (0..<15).map { index in
            Clip(
                url: URL(fileURLWithPath: "/tmp/shot-\(index).png"),
                name: "shot-\(index).png",
                createdAt: base.addingTimeInterval(TimeInterval(index))
            )
        }

        let merged = ClipStore.merged(found: found, hidden: [hiddenURL], limit: ClipStore.limit)

        XCTAssertEqual(merged.count, 12)
        XCTAssertFalse(merged.contains { $0.url == hiddenURL })
        XCTAssertEqual(merged.first?.name, "shot-13.png")
        XCTAssertEqual(merged.last?.name, "shot-2.png")
    }

    @MainActor
    func testUnseenNudgeSetsOnlyOnPostInitialNewClipAndClearsOnMarkSeen() {
        let store = ClipStore()
        let first = Clip(url: URL(fileURLWithPath: "/tmp/first.png"), name: "first.png", createdAt: Date(timeIntervalSince1970: 100))
        let second = Clip(url: URL(fileURLWithPath: "/tmp/second.png"), name: "second.png", createdAt: Date(timeIntervalSince1970: 200))

        store.applyQueryResults([first], isInitialGather: true)
        XCTAssertFalse(store.hasUnseen)

        store.applyQueryResults([first], isInitialGather: false)
        XCTAssertFalse(store.hasUnseen)

        store.applyQueryResults([second, first], isInitialGather: false)
        XCTAssertTrue(store.hasUnseen)

        store.markSeen()
        XCTAssertFalse(store.hasUnseen)

        store.hide(second)
        XCTAssertEqual(store.clips, [first])
    }

    func testRelativeTimeFormatting() {
        let now = Date(timeIntervalSince1970: 100_000)
        XCTAssertEqual(ClipStore.relativeTime(from: now.addingTimeInterval(-30), to: now), String(localized: "now"))
        XCTAssertEqual(ClipStore.relativeTime(from: now.addingTimeInterval(-120), to: now), "2m")
        XCTAssertEqual(ClipStore.relativeTime(from: now.addingTimeInterval(-7200), to: now), "2h")
        XCTAssertEqual(ClipStore.relativeTime(from: now.addingTimeInterval(-172_800), to: now), "2d")
    }

    func testTodayCountOnlyCountsTheCurrentDay() {
        let now = Date()
        let clips = [
            Clip(url: URL(fileURLWithPath: "/a.png"), name: "a", createdAt: now),
            Clip(url: URL(fileURLWithPath: "/b.png"), name: "b", createdAt: now.addingTimeInterval(-172_800)),
        ]
        XCTAssertEqual(ClipStore.todayCount(clips, now: now), 1)
        XCTAssertEqual(ClipStore.todayCount([], now: now), 0)
    }

    func testHeadlineNamesAFolderProblemBeforeAnEmptyPage() {
        XCTAssertEqual(ClipsView.headline(total: 0, today: 0), String(localized: "No screens yet"))
        XCTAssertEqual(ClipsView.headline(total: 0, today: 0, problem: .unreadable), String(localized: "Can't read your screenshots"))
        XCTAssertEqual(ClipsView.headline(total: 0, today: 0, problem: .missing), String(localized: "Screenshot folder not found"))
        XCTAssertNotEqual(ClipsView.headline(total: 0, today: 0, problem: .missing), ClipsView.headline(total: 0, today: 0, problem: .unreadable))
    }
}

@MainActor
final class ClipStoreFolderChangeTests: XCTestCase {
    func testPageOpeningPicksUpAChangedScreenshotFolder() {
        var folder = URL(fileURLWithPath: NSTemporaryDirectory() + "clip-a", isDirectory: true)
        let store = ClipStore()
        store.folderSource = { folder }
        store.restartIfFolderChanged()
        XCTAssertNil(store.watchedFolder, "an off store stays off")

        store.start()
        defer { store.stop() }
        store.restartIfFolderChanged()
        XCTAssertEqual(store.watchedFolder, folder)

        folder = URL(fileURLWithPath: NSTemporaryDirectory() + "clip-b", isDirectory: true)
        store.restartIfFolderChanged()
        XCTAssertEqual(store.watchedFolder, folder)
    }
}
