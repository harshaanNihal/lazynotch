import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ToolsTests: XCTestCase {
    private var suite = ""
    private var defaults = UserDefaults.standard

    override func setUp() {
        super.setUp()
        suite = "com.lazynotch.app.tests.tools.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    // MARK: Tabs

    func testTheToolsTabShowsForAnyToolOrPlugin() {
        XCTAssertFalse(ToolsShown.current(in: defaults))
        for id in ToolsShown.ids {
            defaults.set(true, forKey: id.key)
            XCTAssertTrue(ToolsShown.current(in: defaults), "\(id)")
            defaults.set(false, forKey: id.key)
        }
        defaults.set("weather", forKey: Extensions.pluginsOnKey)
        XCTAssertTrue(ToolsShown.current(in: defaults))
        XCTAssertEqual(ToolsShown.ids.count, 6)
    }

    func testScreensAndShelfShareATabOnlyWhileBothAreOn() {
        func pages(screens: Bool, shelf: Bool) -> [AuxPage?] {
            PanelPageTabs.visibleTabs(showDay: false, showMusic: false, showClips: screens, showRewrite: false, showDispatch: false, canDispatch: false, showShelf: shelf).map(\.page)
        }
        XCTAssertEqual(pages(screens: true, shelf: false), [nil, .clips])
        XCTAssertEqual(pages(screens: false, shelf: true), [nil, .shelf])
        XCTAssertEqual(pages(screens: true, shelf: true), [nil, .shelf])

        defaults.set(true, forKey: ExtensionID.screens.key)
        XCTAssertEqual(ShelfSection.opening(.clips, in: defaults), .clips)
        XCTAssertNil(defaults.string(forKey: ShelfSection.key))
        defaults.set(true, forKey: ExtensionID.shelf.key)
        XCTAssertEqual(ShelfSection.opening(.clips, in: defaults), .shelf)
        XCTAssertEqual(defaults.string(forKey: ShelfSection.key), "screens")
        XCTAssertEqual(ShelfSection.opening(.media, in: defaults), .media)
    }

    /// The whole page, past what the window shows: `NOTCHFLY_CARD_PREVIEWS` names the folder.
    func testDrawsEveryCard() async throws {
        let environment = ProcessInfo.processInfo.environment
        guard CaptureMode.isOn, let folder = environment["NOTCHFLY_CARD_PREVIEWS"], !folder.isEmpty else { throw XCTSkip("NOTCHDECK_CAPTURE is not set") }
        let original = UserDefaults.standard.volatileDomain(forName: UserDefaults.argumentDomain), before = ThemeStore.shared.snapshot
        UserDefaults.standard.setVolatileDomain(original.merging(ToolsShown.ids.map { ($0.key, true) }) { $1 }, forName: UserDefaults.argumentDomain)
        ClipboardHistory.shared.start()
        defer {
            UserDefaults.standard.setVolatileDomain(original, forName: UserDefaults.argumentDomain)
            ThemeStore.shared.restore(before)
        }
        for theme in (environment["NOTCHFLY_TOUR_THEMES"] ?? "night").split(separator: ",").map(String.init) {
            ThemeStore.shared.apply(ThemeSelection(packId: theme, overrides: ThemeOverrides()))
            for (size, width) in [(PanelSize.normal, 358.0), (.expanded, 536)] {
                ThemeStore.shared.size = size
                let month = AnyView(MonthCalendarView(store: .shared, now: Date()).modifier(HomeCard(radius: 18, padding: 15)).frame(width: 358))
                for (name, view) in [("tools", AnyView(ToolsPage())), ("month", month)] {
                    let ground = ThemeStore.shared.resolved.palette.ground
                    let host = NSHostingView(rootView: view.environment(\.cardPage, CardPage(height: 330)).frame(width: width).padding(12).background(ground).fixedSize())
                    let window = NSWindow(contentRect: CGRect(x: -4000, y: -4000, width: 600, height: 1600), styleMask: .borderless, backing: .buffered, defer: false)
                    window.isReleasedWhenClosed = false
                    window.appearance = NSAppearance(named: ThemeStore.shared.resolved.colorScheme == .light ? .aqua : .darkAqua)
                    window.contentView = host
                    window.orderBack(nil)
                    try await Task.sleep(for: .seconds(1))
                    host.frame = CGRect(origin: .zero, size: host.fittingSize)
                    let picture = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
                    host.cacheDisplay(in: host.bounds, to: picture)
                    window.close()
                    let file = URL(fileURLWithPath: folder).appendingPathComponent("all-\(theme)-\(size.rawValue)-\(name).png")
                    try XCTUnwrap(picture.representation(using: .png, properties: [:])).write(to: file)
                }
            }
        }
    }

    // MARK: Timers

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    /// Wednesday 30 December 2026, 14:00.
    private let now = Date(timeIntervalSince1970: 1_798_639_200)

    func testTimersReadWhatWasTyped() throws {
        let lengths: [(String, String, TimeInterval)] = [
            ("10", "", 600), ("10 tea", "tea", 600), ("10m tea", "tea", 600), ("90s", "", 90), ("1h 20m bread", "bread", 4800), ("1h20m", "", 4800),
            ("2 hours", "", 7200), ("5 min 3 eggs", "3 eggs", 300), ("10 2nd coat", "2nd coat", 600), ("1 h", "", 3600),
        ]
        for (text, name, length) in lengths {
            let phrase = try XCTUnwrap(TimerPhrase.parse(text, now: now, calendar: calendar), text)
            XCTAssertEqual(phrase.name, name, text)
            XCTAssertEqual(phrase.ends.timeIntervalSince(now), length, text)
            XCTAssertFalse(phrase.isAlarm, text)
        }
        let times: [(String, String, TimeInterval)] = [
            ("15:30 call", "call", 5400), ("at 3:30pm call mum", "call mum", 5400), ("7pm", "", 5 * 3600), ("12am", "", 10 * 3600), ("12:15 pm", "", 22.25 * 3600), ("13:59", "", 86340), ("9.30", "", 19.5 * 3600),
            ("at 15 call", "call", 3600), ("at 9", "", 19 * 3600),
        ]
        for (text, name, wait) in times {
            let phrase = try XCTUnwrap(TimerPhrase.parse(text, now: now, calendar: calendar), text)
            XCTAssertEqual(phrase.name, name, text)
            XCTAssertEqual(phrase.ends.timeIntervalSince(now), wait, text)
            XCTAssertTrue(phrase.isAlarm, text)
        }
        for text in ["", "tea", "0", "25:00", "7:75", "13pm", "30h", "9999 h"] { XCTAssertNil(TimerPhrase.parse(text, now: now, calendar: calendar), text) }
    }

    func testATimerRingsOnceAndIsKeptUntilRemoved() {
        var rung: [String] = []
        let store = TimerStore(defaults: defaults) { rung.append($0.name) }
        store.add(TimerPhrase(name: "later", ends: Date().addingTimeInterval(500), isAlarm: false))
        store.add(TimerPhrase(name: "tea", ends: Date().addingTimeInterval(100), isAlarm: false))
        XCTAssertEqual(store.timers.map(\.name), ["tea", "later"])

        store.check(now: Date().addingTimeInterval(101))
        store.check(now: Date().addingTimeInterval(102))
        XCTAssertEqual(rung, ["tea"])
        XCTAssertEqual(store.timers.map(\.hasRung), [true, false])

        store.remove(store.timers[0].id)
        XCTAssertEqual(store.timers.map(\.name), ["later"])
    }

    func testATimerThatEndsRingsByItself() async throws {
        var rung = 0
        let store = TimerStore(defaults: defaults) { _ in rung += 1 }
        store.add(TimerPhrase(name: "now", ends: Date().addingTimeInterval(0.1), isAlarm: false))
        for _ in 0..<40 where rung == 0 { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(rung, 1)
    }

    func testTimersSurviveARestartAndAMissedOneRings() {
        let first = TimerStore(defaults: defaults) { _ in }
        first.add(TimerPhrase(name: "missed", ends: Date().addingTimeInterval(1000), isAlarm: true))
        first.add(TimerPhrase(name: "to come", ends: Date().addingTimeInterval(9000), isAlarm: true))

        var rung: [String] = []
        let second = TimerStore(defaults: defaults) { rung.append($0.name) }
        second.start(now: Date().addingTimeInterval(2000))
        XCTAssertEqual(rung, ["missed"])
        XCTAssertEqual(second.timers.count, 2)

        let muchLater = TimerStore(defaults: defaults) { _ in }
        muchLater.start(now: Date().addingTimeInterval(3 * 86400))
        XCTAssertEqual(muchLater.timers, [])
    }

    // MARK: Clipboard

    func testClipboardKeepsMoreOnlyWhileItsToolIsOn() {
        let history = ClipboardHistory()
        history.capacity = ClipboardHistory.toolLimit
        for index in 1...120 { history.record("copy \(index)", types: []) }
        XCTAssertEqual(history.entries.count, 100)
        XCTAssertEqual(history.recent.count, 9)
        XCTAssertEqual(history.recent.first, "copy 120")

        history.capacity = ClipboardHistory.limit
        XCTAssertEqual(history.entries.count, 9)
        history.record("one more", types: [])
        XCTAssertEqual(history.entries.count, 9)
        history.forget("one more")
        XCTAssertEqual(history.entries.first, "copy 120")
    }

    func testClipboardSearchNeedsEveryWord() {
        let entries = ["npm run build", "Café menu\nfor Friday", "build notes"]
        XCTAssertEqual(ClipboardCard.matches(entries, "  "), entries)
        XCTAssertEqual(ClipboardCard.matches(entries, "BUILD"), ["npm run build", "build notes"])
        XCTAssertEqual(ClipboardCard.matches(entries, "friday cafe"), ["Café menu\nfor Friday"])
        XCTAssertEqual(ClipboardCard.matches(entries, "build zebra"), [])
    }

    // MARK: Search

    func testAppsAreRankedByHowTheyMatch() {
        func hit(_ name: String) -> ToolSearch.Hit { .init(url: URL(fileURLWithPath: "/Applications/\(name).app"), name: name, isApp: true) }
        let apps = ["Visual Studio Code", "Calendar", "Xcode", "Calculator", "CodeEdit", "Notes"].map(hit)
        XCTAssertEqual(ToolSearch.best(apps, for: "code").map(\.name), ["CodeEdit", "Visual Studio Code", "Xcode"])
        XCTAssertEqual(ToolSearch.best(apps, for: "vsc").map(\.name), ["Visual Studio Code"])
        XCTAssertEqual(ToolSearch.best(apps, for: "cal").map(\.name), ["Calendar", "Calculator"])
        XCTAssertEqual(ToolSearch.best(apps, for: "zz"), [])
    }

    func testTwoLatinLettersAreTooFewForFiles() {
        XCTAssertFalse(ToolSearch.looksForFiles("js"))
        for text in ["tax", "請求", "세금"] { XCTAssertTrue(ToolSearch.looksForFiles(text), text) }
    }

    func testSearchLeavesOutHiddenAndPackagedFiles() {
        func shows(_ path: String) -> Bool { ToolSearch.isWorthShowing(path, home: "/Users/me") }
        XCTAssertTrue(shows("/Users/me/Documents/plan.pdf"))
        XCTAssertTrue(shows("/Users/me/Projects/App.xcodeproj"))
        for path in ["/Users/me/Library/Caches/plan", "/Users/me/.ssh/config", "/Users/me/code/node_modules/plan.js", "/Users/me/Pictures/Photos.photoslibrary/a.jpg", "/etc/plan", "/Users/meg/plan"] {
            XCTAssertFalse(shows(path), path)
        }
    }

    // MARK: System

    func testSystemComparesTwoLooks() throws {
        let old = SystemReading.Counters(busy: 100, idle: 900, traffic: ["en0": .init(received: .max - 499, sent: 10)], at: now)
        let new = SystemReading.Counters(busy: 150, idle: 1050, traffic: ["en0": .init(received: 1500, sent: 1010), "en5": .init(received: 9_000, sent: 9_000)], at: now.addingTimeInterval(2))
        XCTAssertEqual(try XCTUnwrap(SystemReading.processor(from: old, to: new)), 0.25)
        let speed = try XCTUnwrap(SystemReading.speed(from: old, to: new))
        // The counter started over at 4 GB, and a cable plugged in since the last look has nothing to compare with.
        XCTAssertEqual(speed.down, 1000)
        XCTAssertEqual(speed.up, 500)
        XCTAssertNil(SystemReading.speed(from: old, to: old))
        XCTAssertNil(SystemReading.processor(from: new, to: old))
    }

    func testThisMacCanBeMeasured() async throws {
        let (_, counters) = await SystemReading.now(after: nil)
        var reading = SystemReading()
        // macOS repeats its last count when a busy Mac's programs ask too often.
        for _ in 0..<20 where reading.processor == nil {
            try await Task.sleep(for: .milliseconds(300))
            reading = await SystemReading.now(after: counters).0
        }
        XCTAssertTrue((0...1).contains(try XCTUnwrap(reading.processor)))
        XCTAssertGreaterThan(reading.memoryUsed, 1_000_000_000)
        XCTAssertLessThanOrEqual(reading.memoryUsed, reading.memoryTotal)
        XCTAssertGreaterThan(try XCTUnwrap(reading.diskFree), 0)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(reading.down), 0)
    }

    func testBatteryWords() {
        XCTAssertEqual(SystemCard.words(.init(level: 0.5, isCharging: false, isPluggedIn: true, minutes: 90)), "50%")
        XCTAssertTrue(SystemCard.words(.init(level: 0.5, isCharging: false, isPluggedIn: false, minutes: 90)).hasPrefix("50%, 1"))
    }

    // MARK: Quick tools

    func testColoursAreKeptNewestFirstWithoutDoubles() {
        let picker = ScreenPicker(defaults: defaults)
        for hex in ["#000001", "#000002", "#000001", "#000003", "#000004", "#000005", "#000006", "#000007"] { picker.keep(hex) }
        XCTAssertEqual(picker.colours, ["#000007", "#000006", "#000005", "#000004", "#000003", "#000001"])
        defaults.set(["#123456", "nonsense"], forKey: ScreenPicker.coloursKey)
        XCTAssertEqual(ScreenPicker(defaults: defaults).colours, ["#123456"])
        XCTAssertEqual(ScreenPicker.hex(NSColor(srgbRed: 1, green: 0.5, blue: 0, alpha: 1)), "#ff8000")
    }

    func testTextIsReadFromAPicture() throws {
        let view = NSHostingView(rootView: Text(verbatim: "Hello notch 42").font(.system(size: 40)).foregroundColor(.black).padding(30).background(Color.white))
        view.frame = CGRect(origin: .zero, size: view.fittingSize)
        let picture = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: picture)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("lazynotch-test-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: file) }
        try XCTUnwrap(picture.representation(using: .png, properties: [:])).write(to: file)
        let text: String
        do { text = try ScreenPicker.text(in: file) } catch { throw XCTSkip("macOS can't recognise text on this machine: \(error)") }
        XCTAssertEqual(text, "Hello notch 42")
    }

    func testWallpaperColoursStayReadableOnDarkAndLightThemes() throws {
        for pack in [ThemePack.night, .daylight, .omarchy, .clawdius, .clawdiusLight] {
            for hue in stride(from: 0.0, to: 1, by: 0.08) where !(0.04...0.17).contains(hue) {
                var overrides = ThemeOverrides()
                let isLight = pack.colorScheme == .light
                for (role, hex) in Wallpapers.colours(from: NSColor(colorSpace: .sRGB, hue: hue, saturation: 0.8, brightness: 0.8, alpha: 1), isLight: isLight) { overrides.setColour(role, hex) }
                let resolved = ResolvedTheme.resolve(pack: pack, overrides: overrides)
                XCTAssertEqual(resolved.colorScheme == .light, isLight, "\(pack.id) \(hue)")
                for ink in [resolved.palette.inkPrimary, resolved.palette.inkSecondary, resolved.palette.aliveInk] {
                    for ground in [resolved.palette.ground, resolved.palette.well] {
                        XCTAssertGreaterThanOrEqual(ThemePalette.contrastRatio(ink, ground), 4.5, "\(pack.id) \(hue)")
                    }
                }
            }
        }
    }

    func testWallpaperColoursGoToTheThemeOnScreen() throws {
        let suite = "notchdeck-tests-wallpaper-twin"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let theme = ThemeStore(defaults: defaults, environment: [:], increaseContrast: false, systemIsDark: false, observesSystemAppearance: false)
        theme.setFollowsSystem(true)
        XCTAssertEqual(theme.currentPack.id, ThemePack.daylight.id)
        let wallpapers = Wallpapers(defaults: defaults)
        wallpapers.colour(theme, after: NSColor(srgbRed: 0.1, green: 0.4, blue: 0.9, alpha: 1))
        XCTAssertFalse(theme.overrides.isEmpty, "the light theme that shows is coloured")
        XCTAssertTrue(theme.selection.overrides.isEmpty, "the dark one behind it is not")
        wallpapers.undoTheme(theme)
        XCTAssertTrue(theme.overrides.isEmpty)
    }

    // MARK: Controls

    func testOnlyTheNewestOfWaitingChangesIsMade() async {
        nonisolated final class Made: @unchecked Sendable { let lock = NSLock(); var list: [String] = []; func add(_ s: String) { lock.withLock { list.append(s) } } }
        let writes = LatestWrites(), made = Made()
        for step in 1...50 { writes.send("volume") { made.add("volume \(step)") } }
        writes.send("mute") { made.add("mute") }
        for _ in 0..<100 where made.lock.withLock({ made.list.count }) < 2 { try? await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(Set(made.lock.withLock { made.list }), ["volume 50", "mute"])
    }

    func testKeepAwakeEndsAndLeavesNothingBehind() {
        let awake = StayAwake()
        awake.start(minutes: 60, now: Date())
        XCTAssertTrue(awake.isOn)
        XCTAssertNotNil(awake.until)
        awake.check(now: Date().addingTimeInterval(3599))
        XCTAssertTrue(awake.isOn)
        awake.check(now: Date().addingTimeInterval(3601))
        XCTAssertFalse(awake.isOn, "the hour passed while the Mac slept")
        awake.start(minutes: nil)
        XCTAssertNil(awake.until)
        XCTAssertTrue(awake.isOn)
        awake.stop()
        XCTAssertFalse(awake.isOn)
    }

    // MARK: Month

    func testAMonthIsWholeWeeksFromTheFirstWeekday() {
        for first in [1, 2, 7] {
            var calendar = calendar
            calendar.firstWeekday = first
            for month in 1...12 {
                let date = calendar.date(from: DateComponents(year: 2026, month: month, day: 15))!
                let days = MonthGrid.days(of: date, calendar: calendar)
                XCTAssertEqual(days.count % 7, 0)
                XCTAssertEqual(calendar.component(.weekday, from: days[0]), first)
                let inside = days.filter { calendar.component(.month, from: $0) == month }
                XCTAssertEqual(inside.count, calendar.range(of: .day, in: .month, for: date)!.count, "\(month)")
                XCTAssertLessThan(days.count - inside.count, 14)
            }
        }
        // February 2026 starts on a Sunday and is exactly four weeks.
        XCTAssertEqual(MonthGrid.days(of: calendar.date(from: DateComponents(year: 2026, month: 2, day: 1))!, calendar: calendar).count, 28)
    }

    func testAnEventIsOnEveryDayItCovers() {
        let day = calendar.startOfDay(for: now)
        func at(_ hours: Double) -> Date { day.addingTimeInterval(hours * 3600) }
        func event(_ id: String, _ start: Double, _ end: Double) -> PlannerEvent {
            PlannerEvent(id: id, calendarItemIdentifier: id, title: id, start: at(start), end: at(end), isAllDay: false, color: nil)
        }
        let events = [event("trip", -30, 30), event("evening", -3, 0), event("lunch", 12, 13), event("mark", 0, 0), event("tomorrow", 24, 25)]
        XCTAssertEqual(MonthGrid.events(events, on: day, calendar: calendar).map(\.id), ["trip", "lunch", "mark"])
    }
}
