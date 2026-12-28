import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

@MainActor
final class ShelfStoreTests: XCTestCase {
    private var folder: URL!
    private var list: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("shelf-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        list = folder.appendingPathComponent("support/shelf.json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func file(_ name: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try Data(name.utf8).write(to: url)
        return url
    }

    private func path(_ file: ShelfFile) -> String? {
        if case .at(let url) = file { return url.resolvingSymlinksInPath().path }
        return nil
    }

    func testKeptFilesSurviveARestartAsBookmarksNotCopies() throws {
        let url = try file("a.txt")
        XCTAssertEqual(ShelfStore(file: list).add([url]), 1)

        let again = ShelfStore(file: list)
        XCTAssertEqual(again.items.map(\.name), ["a.txt"])
        XCTAssertEqual(path(again.resolve(again.items[0])), url.resolvingSymlinksInPath().path)
        let saved = try String(contentsOf: list, encoding: .utf8)
        XCTAssertFalse(saved.contains(Data("a.txt".utf8).base64EncodedString()), "the file's contents are not stored")
    }

    private var aside: URL { list.deletingLastPathComponent().appendingPathComponent("shelf.json.damaged") }

    func testAnUnreadableListIsMovedAsideNeverOverwritten() throws {
        let a = try file("a.txt")
        try FileManager.default.createDirectory(at: list.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("older".utf8).write(to: aside)
        let damaged = Data("[{\"name\":".utf8)
        try damaged.write(to: list)

        let store = ShelfStore(file: list)
        XCTAssertTrue(store.couldNotReadList)
        XCTAssertEqual(try Data(contentsOf: list), damaged, "nothing moves until something is saved")
        store.add([a])
        XCTAssertEqual(try Data(contentsOf: aside), damaged, "the older copy is replaced")
        store.add([try file("b.txt")])
        XCTAssertEqual(try Data(contentsOf: aside), damaged, "our own list is not moved aside")
        XCTAssertEqual(ShelfStore(file: list).items.count, 2)
    }

    func testOneBadEntryKeepsTheGoodOnesAndTheOriginal() throws {
        ShelfStore(file: list).add([try file("a.txt")])
        var entries = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: list)) as? [Any])
        entries.append(["name": "no bookmark"])
        let mixed = try JSONSerialization.data(withJSONObject: entries)
        try mixed.write(to: list)

        let store = ShelfStore(file: list)
        XCTAssertEqual(store.items.map(\.name), ["a.txt"])
        XCTAssertTrue(store.couldNotReadList)
        store.clear()
        XCTAssertEqual(try Data(contentsOf: aside), mixed)
    }

    func testAMissingOrGoodListIsNotDamaged() throws {
        XCTAssertFalse(ShelfStore(file: list).couldNotReadList)
        ShelfStore(file: list).add([try file("a.txt")])
        let again = ShelfStore(file: list)
        again.clear()
        XCTAssertFalse(again.couldNotReadList)
        XCTAssertFalse(FileManager.default.fileExists(atPath: aside.path))
    }

    func testRemoveAndClearNeverTouchTheFile() throws {
        let a = try file("a.txt"), b = try file("b.txt")
        let store = ShelfStore(file: list)
        store.add([a, b])

        store.remove(store.items[0])
        store.clear()

        XCTAssertTrue(store.items.isEmpty)
        XCTAssertTrue(ShelfStore(file: list).items.isEmpty)
        XCTAssertEqual(try Data(contentsOf: a), Data("a.txt".utf8))
        XCTAssertEqual(try Data(contentsOf: b), Data("b.txt".utf8))
    }

    func testARenamedFileIsFollowedAndADeletedOneSaysSo() throws {
        let url = try file("a.txt")
        let store = ShelfStore(file: list)
        store.add([url])
        let moved = folder.appendingPathComponent("b.txt")
        try FileManager.default.moveItem(at: url, to: moved)
        XCTAssertEqual(path(store.resolve(store.items[0])), moved.resolvingSymlinksInPath().path)

        try FileManager.default.removeItem(at: moved)
        XCTAssertEqual(store.resolve(store.items[0]), .gone)
        XCTAssertEqual(store.quietProblems(isProtected: { _ in false }).values.first, ShelfFile.gone.problem)
        XCTAssertEqual(store.items.count, 1, "a missing file stays listed until the user removes it")
    }

    func testOpeningThePageLooksAtNothingInAProtectedFolder() throws {
        let url = try file("a.txt")
        let store = ShelfStore(file: list)
        store.add([url])
        try FileManager.default.removeItem(at: url)

        XCTAssertTrue(store.quietProblems(isProtected: { _ in true }).isEmpty)
        for folder in ["Desktop", "Documents", "Downloads", "Library/Mobile Documents", "Library/CloudStorage"] {
            XCTAssertTrue(ShelfStore.isProtected("/Users/x/\(folder)/f", home: "/Users/x"), folder)
        }
        XCTAssertTrue(ShelfStore.isProtected("/Volumes/disk/f", home: "/Users/x"))
        XCTAssertFalse(ShelfStore.isProtected("/Users/x/code/f", home: "/Users/x"))
    }

    func testFoldersAreKeptLinksAreNotTheListStopsAtFiftyAndRepeatsMoveUp() throws {
        let store = ShelfStore(file: list)
        XCTAssertEqual(store.add([URL(string: "https://example.com/a.png")!]), 0)
        XCTAssertEqual(store.add([folder]), 1)

        let first = try file("first")
        store.add([first])
        for n in 0..<ShelfStore.limit { store.add([try file("f\(n)")]) }
        XCTAssertEqual(store.items.count, ShelfStore.limit)
        XCTAssertFalse(store.items.contains { $0.name == "first" }, "the oldest goes")
        XCTAssertTrue(FileManager.default.fileExists(atPath: first.path))

        store.add([folder.appendingPathComponent("f0")])
        XCTAssertEqual(store.items.first?.name, "f0")
        XCTAssertEqual(store.items.filter { $0.name == "f0" }.count, 1)
    }

    func testTheListLivesInTheFolderUninstallRemoves() throws {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let removed = try XCTUnwrap(Uninstaller.validatedApplicationSupportLazyNotchURL(in: support))
        XCTAssertEqual(ShelfStore.defaultFile.deletingLastPathComponent().standardizedFileURL, removed.standardizedFileURL)
    }

    /// The plain "Remove" reads 削除, "delete", in Japanese; the Shelf only takes a file off its list.
    func testTheRemoveTooltipDoesNotSayDeleteInJapanese() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "ja", ofType: "lproj"))
        let japanese = try XCTUnwrap(Bundle(path: path))
        XCTAssertEqual(japanese.localizedString(forKey: "Remove from the Shelf", value: nil, table: nil), "シェルフから取り除く")
    }

    func testOffByDefaultAndTurningItOffBuildsNothing() {
        let suite = "com.lazynotch.app.tests.shelf.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        AppSettings.registerDefaults(in: defaults, domainName: suite)
        XCTAssertFalse(ExtensionID.shelf.isOn(in: defaults))

        let built = ShelfDropController.isCreated
        Extensions.feature(.shelf)?.deactivate()
        XCTAssertEqual(ShelfDropController.isCreated, built)
        if built { XCTAssertFalse(ShelfDropController.shared.isWatching) }
    }

    func testCreaturesTakeADropWhileScreensOrShelfIsOn() {
        let suite = "com.lazynotch.app.tests.shelf.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        for (screens, shelf) in [(false, false), (true, false), (false, true), (true, true)] {
            defaults.set(screens, forKey: ExtensionID.screens.key)
            defaults.set(shelf, forKey: ExtensionID.shelf.key)
            XCTAssertEqual(ScreenDropTarget.takesDrops(in: defaults), screens || shelf, "screens \(screens), shelf \(shelf)")
        }
    }

    func testTheTabShowsOnlyWhileOn() {
        func pages(_ on: Bool) -> [AuxPage?] {
            PanelPageTabs.visibleTabs(showDay: false, showMusic: false, showClips: false, showRewrite: false, showDispatch: false, canDispatch: false, showShelf: on).map(\.page)
        }
        XCTAssertEqual(pages(false), [nil])
        XCTAssertEqual(pages(true), [nil, .shelf])
        XCTAssertEqual(NotchContentView.auxPage(forRoute: "shelf"), .shelf)
    }

    /// Pictures for a person to look at, only when asked for.
    func testPictures() throws {
        guard let out = ProcessInfo.processInfo.environment["SHELF_PICTURES"] else { throw XCTSkip("SHELF_PICTURES not set") }
        let store = ShelfStore(file: nil)
        let model = ShelfBandModel()
        model.notchHeight = 38
        model.agents = [
            FlockMember(id: "a", title: "lighthouse", mood: .working, startedAt: nil),
            FlockMember(id: "b", title: "harbor", mood: .idle, startedAt: nil),
        ]
        model.places = ShelfPlace.offered(agents: [("a", "lighthouse", Date()), ("b", "harbor", .distantPast)], fileCount: 1)
        model.hovered = model.places[2]
        func save(_ name: String, _ view: some View, size: CGSize) throws {
            let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height).background(Color.gray).environment(\.colorScheme, .dark))
            host.frame = CGRect(origin: .zero, size: size)
            let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.contentView = host
            host.layoutSubtreeIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(1))
            let rep = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: rep)
            try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: out).appendingPathComponent(name))
        }
        let band = CGSize(width: ShelfBandGeometry.width, height: 38 + ShelfBandGeometry.placesHeight)
        try save("band.png", ShelfBandView(model: model), size: band)
        let kept = ShelfBandModel()
        kept.notchHeight = 38
        kept.message = "Given to lighthouse"
        try save("band-given.png", ShelfBandView(model: kept), size: band)
        try save("tab.png", ShelfView(store: store).padding(12).background(Color.black), size: CGSize(width: 440, height: 220))
        try save("tab-empty.png", ShelfView(store: ShelfStore(file: URL(fileURLWithPath: "/nonexistent/shelf.json"))).padding(12).background(Color.black), size: CGSize(width: 440, height: 90))
        // On cards: many files with long names, and a saved list that was only half readable.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let list = folder.appendingPathComponent("shelf.json")
        try Data("[{}]".utf8).write(to: list)
        let full = ShelfStore(file: list)
        let files = ["Invoice.pdf", "a-very-long-screen-recording-name-from-today.mov", "Header.png", "fonts.zip", "notes.txt", "data.csv", "logo.svg", "plan.md", "b.pdf"]
            .map { folder.appendingPathComponent($0) }
        try files.forEach { try Data().write(to: $0) }
        full.add(files)
        let original = ThemeStore.shared.snapshot
        defer { ThemeStore.shared.restore(original) }
        for size in PanelSize.allCases {
            ThemeStore.shared.size = size
            try save("cards-\(size.rawValue).png", ShelfView(store: full).padding(14).environment(\.cardPage, CardPage(height: 380))
                .frame(maxHeight: .infinity, alignment: .top), size: CGSize(width: size.width, height: 420))
        }
    }
}

final class ShelfDragTests: XCTestCase {
    private let geometry = ShelfBandGeometry(notch: CGRect(x: 600, y: 962, width: 240, height: 38))
    private let atNotch = CGPoint(x: 720, y: 1000)
    private let inBand = CGPoint(x: 520, y: 920)
    private let far = CGPoint(x: 720, y: 500)

    private func move(_ drag: inout ShelfDrag, to point: CGPoint, count: Int = 2, files: Int = 1, allowed: Bool = true) {
        drag.moved(to: point, changeCount: count, fileCount: { files }, geometry: geometry, allowed: allowed)
    }

    private func started() -> ShelfDrag {
        var drag = ShelfDrag()
        drag.mouseDown(changeCount: 1)
        return drag
    }

    func testAFileDragOpensAtTheNotchStaysInTheBandAndClosesOnLeaving() {
        var drag = started()
        move(&drag, to: far)
        XCTAssertEqual(drag.phase, .carrying(files: 1))
        move(&drag, to: inBand)
        XCTAssertEqual(drag.phase, .carrying(files: 1), "beside the notch does not open it")
        move(&drag, to: atNotch)
        XCTAssertEqual(drag.phase, .open(files: 1))
        move(&drag, to: inBand)
        XCTAssertEqual(drag.phase, .open(files: 1))
        move(&drag, to: far)
        XCTAssertEqual(drag.phase, .carrying(files: 1))
        drag.ended()
        XCTAssertEqual(drag.phase, .idle)
    }

    func testAnOldDragPasteboardIsNotADrag() {
        var drag = started()
        // A window being moved: the pasteboard still holds the last drag's files, unchanged.
        move(&drag, to: atNotch, count: 1)
        XCTAssertEqual(drag.phase, .idle)
        drag.ended()
        move(&drag, to: atNotch, count: 5)
        XCTAssertEqual(drag.phase, .idle, "no mouse-down seen")
    }

    func testOtherDragsAndAnOpenPanelNeverOpenIt() {
        var drag = started()
        move(&drag, to: atNotch, files: 0)
        move(&drag, to: atNotch)
        XCTAssertEqual(drag.phase, .idle)

        drag = started()
        move(&drag, to: atNotch, allowed: false)
        XCTAssertEqual(drag.phase, .carrying(files: 1))
    }

    func testTheMenuBarBesideTheNotchIsNeverCovered() {
        for x: CGFloat in [500, 599, 841, 900] {
            let point = CGPoint(x: x, y: 990)
            XCTAssertFalse(geometry.opens(at: point), "\(x)")
            XCTAssertFalse(geometry.holds(point), "\(x)")
            XCTAssertNil(geometry.place(at: point, count: 3))
        }
        XCTAssertFalse(geometry.opens(at: CGPoint(x: 720, y: 930)), "only a short way below")
    }

    func testPlacesAreEqualColumnsBelowTheNotch() {
        let band = geometry.band
        XCTAssertNil(geometry.place(at: atNotch, count: 4), "the notch row holds no place")
        let column = (band.width - 2 * ShelfBandGeometry.side) / 4
        XCTAssertEqual((0..<4).map { geometry.place(at: CGPoint(x: band.minX + ShelfBandGeometry.side + column * (CGFloat($0) + 0.5), y: 900), count: 4) }, [0, 1, 2, 3])
        XCTAssertEqual(geometry.place(at: CGPoint(x: band.minX, y: band.minY), count: 2), 0)
        XCTAssertNil(geometry.place(at: far, count: 2))
    }

    func testThreeAgentsMostRecentFirstAndNoneForSeveralFiles() {
        let agents = (1...4).map { (id: "\($0)", name: "a\($0)", lastActive: Date(timeIntervalSince1970: Double($0))) }
        XCTAssertEqual(ShelfPlace.offered(agents: agents, fileCount: 1).map(\.id), ["keep", "airdrop", "agent-4", "agent-3", "agent-2"])
        XCTAssertEqual(ShelfPlace.offered(agents: agents, fileCount: 2), [.keep, .airDrop])
        XCTAssertEqual(ShelfPlace.offered(agents: agents, fileCount: 1, namesAreHidden: true), [.keep, .airDrop])
    }

    func testABandThatNamesAnAgentClosesOnceNamesAreHidden() {
        let named: [ShelfPlace] = [.keep, .airDrop, .agent(id: "a", name: "secret-project")]
        XCTAssertTrue(ShelfPlace.mustClose(named, namesAreHidden: true))
        XCTAssertFalse(ShelfPlace.mustClose(named, namesAreHidden: false))
        XCTAssertFalse(ShelfPlace.mustClose([.keep, .airDrop], namesAreHidden: true), "Keep and AirDrop stay during a call")
    }

    func testOnlyFilesCount() throws {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("shelf-test-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let file = URL(fileURLWithPath: "/tmp/a.txt")

        pasteboard.clearContents()
        pasteboard.writeObjects([file as NSURL, file as NSURL])
        XCTAssertEqual(ShelfDrag.fileCount(on: pasteboard), 2)

        pasteboard.clearContents()
        pasteboard.setString("hello", forType: .string)
        XCTAssertEqual(ShelfDrag.fileCount(on: pasteboard), 0)

        pasteboard.clearContents()
        pasteboard.writeObjects([URL(string: "https://example.com")! as NSURL])
        XCTAssertEqual(ShelfDrag.fileCount(on: pasteboard), 0)

        // A web page's image: a temporary file, with the HTML it came from.
        let item = NSPasteboardItem()
        item.setString(file.absoluteString, forType: .fileURL)
        item.setString("<img>", forType: .html)
        pasteboard.clearContents()
        pasteboard.writeObjects([item])
        XCTAssertEqual(ShelfDrag.fileCount(on: pasteboard), 0)
    }
}

@MainActor
final class ShelfGiveTests: XCTestCase {
    private let file = URL(fileURLWithPath: "/tmp/a file.txt")
    private let tmux = TerminalTarget.tmux(socket: "/tmp/s", pane: "%1")

    private func member(_ mood: PetMood) -> FlockMember { FlockMember(id: "a", title: "a", mood: mood, startedAt: nil) }

    func testTheAgentIsCheckedAgainAtTheMomentOfTheDrop() async {
        var sent: [String] = []
        func give(_ members: [FlockMember]) async -> Bool {
            await ScreenHandoff.give(file, toAgent: "a", targets: { members }, resolve: { _ in self.tmux }) { _, text in
                sent.append(text)
                return true
            }
        }
        let waiting = await give([member(.needsYou)])
        let gone = await give([])
        XCTAssertFalse(waiting)
        XCTAssertFalse(gone)
        XCTAssertEqual(sent, [])
        let ready = await give([member(.working)])
        XCTAssertTrue(ready)
        XCTAssertEqual(sent, ["/tmp/a file.txt"])
    }

    func testTheShelfOffersOnlyRestingAgents() {
        let herdr = [member(.idle), member(.asleep), member(.working), member(.needsYou)]
        XCTAssertEqual(ShelfActions.resting(herdr, sessions: []).map(\.mood), [.idle, .asleep])

        func offered(_ change: (inout SessionLifecycle) -> Void) -> Int {
            var lifecycle = SessionLifecycle(cwd: "/tmp/p", lastActivity: Date())
            change(&lifecycle)
            let session = SessionData(
                sessionKey: ProviderSessionKey(provider: .claude, rawSessionId: "s"), cwd: "/tmp/p", lifecycle: lifecycle
            )
            // The creature still looks idle: the session's own state decides.
            let creature = FlockMember(id: session.id, title: "p", mood: .idle, startedAt: nil)
            return ShelfActions.resting([creature], sessions: [session]).count
        }
        XCTAssertEqual(offered { _ in }, 1)
        XCTAssertEqual(offered { $0.helpers["h"] = Subagent(id: "h", now: Date()) }, 0, "a helper can raise a prompt")
        XCTAssertEqual(offered { $0.isProcessing = true }, 0)
        XCTAssertEqual(offered { $0.task = .working }, 0)
        XCTAssertEqual(offered { $0.isUnconfirmed = true }, 0)
        XCTAssertEqual(offered { $0.pendingQuestions = [PendingQuestion(question: "?", header: nil, options: [])] }, 0)
    }

    func testTheDropIsRefusedOnceTheAgentStartsWorkingAndNamesNobodyWhileHidden() async {
        var sent: [String] = []
        var mood = PetMood.working
        var hidden = false
        func give() async -> String {
            await ShelfActions.give(
                file, toAgent: "a", name: "secret-project",
                targets: { ShelfActions.resting([self.member(mood)], sessions: []) },
                resolve: { _ in self.tmux },
                send: { _, text in sent.append(text); return true },
                namesAreHidden: { hidden }
            )
        }
        let refused = await give()
        XCTAssertEqual(refused, "Couldn't send")
        XCTAssertEqual(sent, [])
        mood = .idle
        let shown = await give()
        XCTAssertEqual(shown, "Given to secret-project")
        hidden = true
        let nameless = await give()
        XCTAssertEqual(nameless, "Sent")
    }
}
