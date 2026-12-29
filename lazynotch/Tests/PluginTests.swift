import SwiftUI
import XCTest
@testable import lazynotch

/// The helper here is the real one: this app's program, started inside macOS's sandbox.
@MainActor
final class PluginTests: XCTestCase {
    private var root: URL!
    private var defaults: UserDefaults!
    private let suite = "com.lazynotch.app.tests.plugins"

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("plugins-\(UUID().uuidString)")
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: root)
        defaults.removePersistentDomain(forName: suite)
    }

    private func files(id: String = "demo", version: String = "1.0.0", sites: [String]? = nil, reminders: Bool? = nil, code: String = "function update(e) { return {} }") throws -> [String: Data] {
        let file = PluginFile(id: id, name: "Demo", version: version, author: "Someone", licence: "MIT", about: "A demo", sites: sites, reminders: reminders)
        return [PluginFile.fileName: try JSONEncoder().encode(file), PluginFile.codeName: Data(code.utf8)]
    }

    private func run(_ body: String, sites: Set<String> = [], reminders: Bool = false, event: PluginRunner.Event = .init(kind: "open"), state: String = "{}",
                     limits: PluginRunner.Limits = .init(), fetch: @escaping PluginRunner.Fetch = { _, _, _ in "page" }) async throws -> PluginAnswer {
        try await PluginRunner.run(code: "function update(event) { \(body) }", needs: .init(sites: sites, reminders: reminders), event: event, state: state, limits: limits, fetch: fetch)
    }

    private func failure(_ work: () async throws -> PluginAnswer) async -> String {
        do { return "no error: \(try await work())" } catch { return error.localizedDescription }
    }

    func testARunShowsRemembersAndSpeaksOnlyIfItMay() async throws {
        let code = "return { state: { n: event.state.n + 1 }, say: 'time to stand', again: 5, show: [{ text: event.kind + event.value, style: 'big' }, { row: 'A', value: 'B' }] }"
        let quiet = try await run(code, event: .init(kind: "enter", id: "x", value: " hi"), state: #"{"n":1}"#)
        XCTAssertEqual(quiet, PluginAnswer(items: [.text("enter hi", .big), .row("A", value: "B", symbol: nil)], state: #"{"n":2}"#, say: nil, again: 5))
        let loud = try await run(code, reminders: true, state: #"{"n":1}"#)
        XCTAssertEqual(loud.say, "time to stand")
    }

    /// Dates need the time zone files; without them the JavaScript engine crashes.
    func testDatesWork() async throws {
        let answer = try await run("return { show: [{ text: new Date(0).toLocaleDateString('en-GB', { weekday: 'long', timeZone: 'UTC' }) }, { text: String(new Date(0).getHours()) }] }")
        XCTAssertEqual(answer.items, [.text("Thursday", nil), .text(String(Calendar.current.component(.hour, from: Date(timeIntervalSince1970: 0))), nil)])
    }

    func testOnlyAgreedSitesAreFetched() async throws {
        let page = try await run("return { show: [{ text: get('https://api.example.com/x') }] }", sites: ["api.example.com"])
        XCTAssertEqual(page.items, [.text("page", nil)])
        for address in ["https://other.example.com/", "http://api.example.com/", "https://api.example.com:8443/", "https://a:b@api.example.com/", "file:///etc/hosts", "https://api.example.com.evil.com/"] {
            let message = await failure { try await self.run("get('\(address)'); return {}", sites: ["api.example.com"]) }
            XCTAssertTrue(message.contains("wasn't added with that site"), "\(address): \(message)")
        }
    }

    func testOneThatNeverEndsEatsMemoryOrCrashesIsStopped() async throws {
        async let endless = failure { try await self.run("while (true) {}", limits: .init(processorSeconds: 0.5)) }
        async let greedy = failure { try await self.run("const a = []; while (true) a.push(new Array(100000).fill(1.5))", limits: .init(processorSeconds: 30, bytes: 120 * 1024 * 1024)) }
        async let broken = failure { try await self.run("return nothing.here") }
        async let wrong = failure { try await self.run("return 5") }
        let messages = await (endless, greedy, broken, wrong)
        XCTAssertEqual(messages.0, "It never finished, so it was stopped.")
        XCTAssertEqual(messages.1, "It used too much memory, so it was stopped.")
        XCTAssertTrue(messages.2.contains("nothing"), messages.2)
        XCTAssertEqual(messages.3, "update(event) must return an object.")
    }

    /// The lock itself, tried with a program that would do harm if it could.
    func testTheLockKeepsFilesNetworkAndProgramsOut() throws {
        func locked(_ program: String, _ arguments: [String]) throws -> Int32 {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/sandbox-exec")
            process.arguments = ["-D", "PROGRAM=\(program)", "-D", "APP=/usr/bin", "-p", PluginHost.sandbox, program] + arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus
        }
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let secret = root.appendingPathComponent("secret").path
        try Data("x".utf8).write(to: URL(fileURLWithPath: secret))
        XCTAssertEqual(try locked("/usr/bin/true", []), 0)
        XCTAssertNotEqual(try locked("/usr/bin/head", [secret]), 0)
        XCTAssertNotEqual(try locked("/usr/bin/touch", [root.appendingPathComponent("new").path]), 0)
        XCTAssertNotEqual(try locked("/usr/bin/env", ["/bin/echo", "hi"]), 0)
        XCTAssertNotEqual(try locked("/usr/bin/nc", ["-z", "-w", "1", "127.0.0.1", "9"]), 0)
    }

    func testManifestsAreCheckedAndPrivateNamesRefused() throws {
        for site in ["localhost", "127.0.0.1", "nas.local", "router.lan", "https://a.com", "a.com/x", "*.a.com", "A.com"] { XCTAssertFalse(PluginFile.isUsableSite(site), site) }
        XCTAssertTrue(PluginFile.isUsableSite("api.open-meteo.com"))
        XCTAssertThrowsError(try PluginFile.read(files(id: "../up")))
        XCTAssertThrowsError(try PluginFile.read(files(sites: ["localhost"])))
        XCTAssertNoThrow(try PluginFile.read(files(sites: ["a.example.com"])))
    }

    func testAChangedPluginIsOffUntilItIsAgreedToAgain() throws {
        let library = PluginLibrary(folder: root)
        try library.add(files())
        XCTAssertEqual(library.installed().map(\.isOn), [true])
        for (name, data) in try files(sites: ["a.example.com"]) { try data.write(to: root.appendingPathComponent("demo/\(name)")) }
        XCTAssertEqual(library.installed().map(\.isOn), [false])
        XCTAssertThrowsError(try library.set("demo", on: true))
        try library.add(files(sites: ["a.example.com"]))
        XCTAssertEqual(library.installed().map(\.isOn), [true])
        try library.remove("demo")
        XCTAssertEqual(library.installed(), [])
    }

    func testTheCommandAddsOnlyAfterAYes() async throws {
        let library = PluginLibrary(folder: root.appendingPathComponent("library")), source = root.appendingPathComponent("source")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        for (name, data) in try files(sites: ["a.example.com"]) { try data.write(to: source.appendingPathComponent(name)) }
        var said: [String] = []
        do {
            try await PluginCommand.run(["add", source.path], library: library, client: ThemeStoreClient(), agree: { _ in false }, output: { said.append($0) })
            XCTFail("added without a yes")
        } catch {}
        XCTAssertTrue(said.contains { $0.contains("a.example.com") })
        XCTAssertEqual(library.installed(), [])
        try await PluginCommand.run(["add", source.path], library: library, client: ThemeStoreClient(), agree: { _ in true }, output: { _ in })
        XCTAssertEqual(library.installed().map(\.id), ["demo"])
    }

    func testAClickDuringARunIsKeptAndARunFromBeforeAChangeIsNot() async throws {
        let store = PluginStore(library: PluginLibrary(folder: root), defaults: defaults) { _, _ in }
        let slow = "const end = Date.now() + 300; while (Date.now() < end) {}"
        try store.add(files(code: "function update(e) { \(slow); return { state: { seen: (e.state.seen || '') + e.kind + e.id + ' ' } } }"))
        store.run("demo")
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(store.running, ["demo"])
        store.run("demo", .init(kind: "press", id: "A"))
        store.run("demo", .init(kind: "open"))
        try await finish(store) { store.memories["demo"]?.state.contains("pressA") == true }
        XCTAssertFalse(store.memories["demo"]!.state.contains("pressA open"), "the refresh must not replace the click")

        // Taken away and put back while it runs: only the new run counts.
        store.run("demo", .init(kind: "press", id: "old"))
        try await Task.sleep(for: .milliseconds(100))
        let kept = try PluginLibrary.files(in: root.appendingPathComponent("demo"))
        try store.remove("demo")
        try store.add(kept)
        try await finish(store) { store.memories["demo"]?.state == #"{"seen":"open "}"# }
    }

    func testTheStoreRunsRemindersInTheBackgroundAndHidesTheTabWithoutPlugins() async throws {
        var said: [String] = []
        let store = PluginStore(library: PluginLibrary(folder: root), defaults: defaults) { said.append("\($0.id): \($1)") }
        XCTAssertNil(defaults.string(forKey: PluginStore.onKey))
        try store.add(files(reminders: true, code: "function update(e) { return { say: e.kind == 'timer' ? 'now' : '', again: 1, show: [{ text: e.kind }] } }"))
        XCTAssertTrue(PanelPageTabs.currentTabs(in: defaults).contains { $0.page == .tools })
        try await finish(store)
        XCTAssertEqual(store.memories["demo"]?.items, [.text("open", nil)])
        store.tick()
        XCTAssertTrue(store.running.isEmpty, "it isn't due yet")
        store.tick(now: Date().addingTimeInterval(90))
        try await finish(store) { store.memories["demo"]?.items == [.text("timer", nil)] }
        XCTAssertEqual(said, ["demo: now"])
        try store.set("demo", on: false)
        XCTAssertFalse(PanelPageTabs.currentTabs(in: defaults).contains { $0.page == .tools })
    }

    /// Pictures only, for the eye: the rows sit below the fold in the page tour.
    /// A store on this Mac, holding these plugins.
    private func makeStore(_ plugins: [[String: Data]]) async throws -> ThemeStoreClient {
        let place = root.appendingPathComponent("the-store")
        var client = ThemeStoreClient()
        client.base = URL(fileURLWithPath: place.path, isDirectory: true)
        for files in plugins {
            let dir = place.appendingPathComponent("plugins/\(try PluginFile.read(files).file.id)")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            for (name, data) in files { try data.write(to: dir.appendingPathComponent(name)) }
        }
        try await PluginCommand.run(["index", place.path], library: PluginLibrary(folder: root), client: client, agree: { _ in false }, output: { _ in })
        return client
    }

    func testTheStoreAddsAndUpdatesAndAsksWhenAPluginWantsMore() async throws {
        let library = PluginLibrary(folder: root.appendingPathComponent("mine"))
        var said: [String] = [], answer = false, asked = 0
        func command(_ words: String..., client: ThemeStoreClient) async throws -> String {
            said = []
            try await PluginCommand.run(words, library: library, client: client, agree: { _ in asked += 1; return answer }, output: { said.append($0) })
            return said.joined(separator: "\n")
        }
        var client = try await makeStore([files(sites: ["a.example.com"])])
        let found = try await command("search", "demo", client: client)
        XCTAssertTrue(found.contains("A demo"))
        do { _ = try await command("add", "demo", client: client); XCTFail("added without a yes") } catch {}
        XCTAssertTrue(said.contains { $0.contains("a.example.com") }, "says what it may do before asking")
        XCTAssertTrue(library.installed().isEmpty)
        answer = true
        _ = try await command("add", "demo", client: client)
        XCTAssertEqual(library.installed().first?.receipt.source, "store")

        // Nothing new to agree to: no question. Off stays off.
        try library.set("demo", on: false)
        asked = 0
        client = try await makeStore([files(version: "1.10.0", sites: ["a.example.com"])])
        _ = try await command("update", client: client)
        XCTAssertEqual(asked, 0)
        XCTAssertEqual(library.installed().map(\.file.version), ["1.10.0"])
        XCTAssertFalse(library.installed()[0].isOn)

        // One more site: a question, and no means it stays as it was.
        client = try await makeStore([files(version: "1.11.0", sites: ["a.example.com", "b.example.com"])])
        answer = false
        _ = try await command("update", client: client)
        XCTAssertEqual(asked, 1)
        XCTAssertEqual(library.installed().map(\.file.version), ["1.10.0"])
        answer = true
        _ = try await command("update", client: client)
        XCTAssertEqual(library.installed().map(\.file.version), ["1.11.0"])

        // Changed during the download: left alone.
        let entry = try await client.plugins()[0], stale = library.installed()[0]
        try library.set("demo", on: true)
        let fetched = try await client.files(of: entry)
        XCTAssertThrowsError(try library.add(fetched, source: "store", replacing: stale))
        try library.remove("demo")
        XCTAssertThrowsError(try library.add(fetched, source: "store", replacing: stale), "a removed plugin must not come back")
        try library.add(fetched, source: "store")

        // One from a folder is never offered the store's, and doesn't get what the other kept.
        library.remember(.init(state: #"{"town":"x"}"#), for: "demo")
        try library.add(files())
        XCTAssertEqual(library.memory("demo").state, "{}")
        let none = try await command("update", client: client)
        XCTAssertEqual(none, "Everything is up to date.")
    }

    func testTheStoreRefusesChangedFilesAndAListThatSaysLess() async throws {
        let library = PluginLibrary(folder: root.appendingPathComponent("mine"))
        let client = try await makeStore([files(sites: ["a.example.com"])])
        let place = root.appendingPathComponent("the-store"), code = place.appendingPathComponent("plugins/demo/main.js")
        func assertRefused(_ words: [String], saying part: String, line: UInt = #line) async {
            do {
                try await PluginCommand.run(words, library: library, client: client, agree: { _ in true }, output: { _ in })
                XCTFail("not refused", line: line)
            } catch { XCTAssertTrue(error.localizedDescription.contains(part), error.localizedDescription, line: line) }
        }
        let list = place.appendingPathComponent("plugins.json"), honest = try Data(contentsOf: list)
        var index = try JSONDecoder().decode(PluginIndex.self, from: honest)
        index.plugins[0].plugin.sites = nil
        try JSONEncoder().encode(index).write(to: list)
        await assertRefused(["add", "demo"], saying: "isn't what the store's list says")
        try honest.write(to: list)
        try Data("function update() { return { show: [] } }".utf8).write(to: code)
        await assertRefused(["add", "demo"], saying: "isn't the file the store reviewed")
        await assertRefused(["index", place.path], saying: "version above 1.0.0")
        try Data().write(to: place.appendingPathComponent("plugins/demo/run.sh"))
        await assertRefused(["index", place.path], saying: "run.sh")
        await assertRefused(["add", "nothing"], saying: "isn't in the store")
        XCTAssertTrue(library.installed().isEmpty)
    }

    func testRowsDraw() async throws {
        guard let dir = ProcessInfo.processInfo.environment["NOTCHFLY_CARD_PREVIEWS"], !dir.isEmpty else { throw XCTSkip("no folder") }
        let store = PluginStore(library: PluginLibrary(folder: root), defaults: defaults) { _, _ in }
        try store.add(files(sites: ["api.example.com"], reminders: true))
        store.client = try await makeStore([files(id: "one-more")])
        try await store.look()
        let renderer = ImageRenderer(content: PluginRows(store: store, opened: "demo").padding(14).frame(width: 380).background(Color.black))
        renderer.scale = 2
        let rep = try XCTUnwrap(NSBitmapImageRep(data: try XCTUnwrap(renderer.nsImage?.tiffRepresentation)))
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: dir).appendingPathComponent("plugin-rows.png"))
    }

    private func finish(_ store: PluginStore, _ isDone: () -> Bool = { true }) async throws {
        for _ in 0..<200 {
            try await Task.sleep(for: .milliseconds(25))
            if store.running.isEmpty, isDone(), store.memories["demo"]?.ranAt != nil { return }
        }
        XCTFail("it never finished")
    }
}
