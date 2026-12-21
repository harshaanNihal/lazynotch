import XCTest
@testable import lazynotch

final class AdapterGuardTests: XCTestCase {
    private let fw = "/Users/x/Library/Caches/Notchfly/MediaRemoteAdapter.framework"

    func testMatchesOurOrphans() {
        XCTAssertTrue(AdapterGuard.isOrphan(ppid: 1, command: "/usr/bin/perl /A/Resources/mediaremote-adapter.pl \(fw) stream --micros"))
        XCTAssertTrue(AdapterGuard.isOrphan(ppid: 1, command: "/usr/bin/perl /A/Resources/notchfly-adapter-guard.pl 123 /A/Resources/mediaremote-adapter.pl \(fw) stream"))
    }

    func testRejectsOthers() {
        let ours = "/usr/bin/perl /A/Resources/mediaremote-adapter.pl \(fw) stream"
        XCTAssertFalse(AdapterGuard.isOrphan(ppid: 4242, command: ours))
        XCTAssertFalse(AdapterGuard.isOrphan(ppid: 1, command: "/usr/bin/perl /tmp/other.pl --flag"))
        XCTAssertFalse(AdapterGuard.isOrphan(ppid: 1, command: "/usr/bin/perl /A/mediaremote-adapter.pl /other/Foo.framework stream"))
        XCTAssertFalse(AdapterGuard.isOrphan(ppid: 1, command: "/usr/bin/python3 /A/mediaremote-adapter.pl \(fw) stream"))
    }

    func testArguments() {
        let a = AdapterGuard.arguments(
            guardScript: URL(fileURLWithPath: "/g.pl"), appPID: 77, adapterScript: URL(fileURLWithPath: "/a.pl"),
            framework: URL(fileURLWithPath: "/f.framework"), adapterArgs: ["stream", "--micros"])
        XCTAssertEqual(a, ["/g.pl", "77", "/a.pl", "/f.framework", "stream", "--micros"])
    }

    func testGuardKillsChildWhenParentDies() throws {
        let script = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("lazynotch/Resources/notchfly-adapter-guard.pl")
        // Fake parent: a shell that starts the guard (guarding the shell's own pid) with a dummy child that prints its pid.
        let parent = Process()
        parent.executableURL = URL(fileURLWithPath: "/bin/sh")
        parent.arguments = ["-c", "/usr/bin/perl \"$0\" $$ -e '$|=1; print \"$$\\n\"; sleep 30' & echo guard=$!; wait", script.path]
        let out = Pipe()
        parent.standardOutput = out
        try parent.run()
        var text = ""
        let readDeadline = Date().addingTimeInterval(5)
        while Date() < readDeadline, text.split(separator: "\n").count < 2 {
            text += String(decoding: out.fileHandleForReading.availableData, as: UTF8.self)
        }
        let lines = text.split(separator: "\n")
        let guardPid = try XCTUnwrap(lines.first.flatMap { Int32($0.dropFirst("guard=".count)) })
        let childPid = try XCTUnwrap(lines.dropFirst().first.flatMap { Int32($0) })
        XCTAssertEqual(kill(guardPid, 0), 0)
        XCTAssertEqual(kill(childPid, 0), 0)
        kill(parent.processIdentifier, SIGKILL)
        let deadline = Date().addingTimeInterval(3)
        while (kill(guardPid, 0) == 0 || kill(childPid, 0) == 0) && Date() < deadline { Thread.sleep(forTimeInterval: 0.1) }
        XCTAssertNotEqual(kill(guardPid, 0), 0, "guard must exit once its parent is gone")
        XCTAssertNotEqual(kill(childPid, 0), 0, "child must be killed with the guard")
    }
}
