import Foundation

/// Launch arguments and orphan detection for `notchfly-adapter-guard.pl`, which makes the perl adapter die with the app.
nonisolated enum AdapterGuard {
    static let frameworkMarker = "Library/Caches/Notchfly/MediaRemoteAdapter.framework"

    /// `perl guard.pl <appPid> <adapter.pl> <framework> <adapter args...>`
    static func arguments(guardScript: URL, appPID: Int32, adapterScript: URL, framework: URL, adapterArgs: [String]) -> [String] {
        [guardScript.path, String(appPID), adapterScript.path, framework.path] + adapterArgs
    }

    /// True only for our own leftover helper: parent is launchd, `/usr/bin/perl` running one of our two scripts on our framework.
    static func isOrphan(ppid: Int32, command: String) -> Bool {
        ppid == 1
            && command.hasPrefix("/usr/bin/perl ")
            && (command.contains("/mediaremote-adapter.pl ") || command.contains("/notchfly-adapter-guard.pl "))
            && command.contains(frameworkMarker)
    }

    /// Kills orphans found via `ps`. Blocking; call off the main thread.
    static func sweepOrphans() {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/ps")
        p.arguments = ["-axww", "-o", "pid=,ppid=,command="]
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        for line in (String(data: data, encoding: .utf8) ?? "").split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard parts.count == 3, let pid = Int32(parts[0]), let ppid = Int32(parts[1]), pid > 1,
                  isOrphan(ppid: ppid, command: String(parts[2])) else { continue }
            kill(pid, SIGTERM)
        }
    }
}
