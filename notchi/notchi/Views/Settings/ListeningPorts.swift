import Foundation

/// A localhost TCP port one of the user's own processes listens on, offered as a Local services suggestion.
nonisolated struct ListeningPort: Equatable, Identifiable, Sendable {
    let port: Int
    let command: String

    var id: Int { port }
    var label: String { "\(port) · \(command)" }
    var url: URL { URL(string: "http://localhost:\(port)")! }
}

nonisolated enum ListeningPorts {
    /// macOS's own listeners (AirPlay receiver, Handoff) are never dev servers.
    static let ignoredCommands: Set<String> = ["ControlCenter", "rapportd", "sharingd", "identityservicesd"]
    private static let localHosts: Set<String> = ["*", "127.0.0.1", "[::1]", "localhost"]
    /// Ports at or above this are ephemeral: picked by the system for a single app, not something to watch.
    private static let ephemeralStart = 49152

    /// Desktop apps (Google Chrome, Cursor Helper) listen on local ports but are not servers to watch.
    static func isDesktopApp(_ command: String) -> Bool {
        command.contains(" ") || command.contains("\\x20") || command.hasSuffix("Helper") || desktopApps.contains(command)
    }
    private static let desktopApps: Set<String> = ["Cursor", "Code", "Slack", "Spotify", "Discord", "Electron", "Figma", "Notion", "Zoom"]

    /// Parses `lsof -F pcn` output: lowest ports first, one per port, at most `limit`.
    static func parse(_ output: String, limit: Int = 6) -> [ListeningPort] {
        var command = ""
        var ports: [Int: String] = [:]
        for line in output.split(separator: "\n") {
            guard let field = line.first else { continue }
            let value = String(line.dropFirst())
            switch field {
            case "p":
                command = ""
            case "c":
                command = value
            case "n":
                guard let colon = value.lastIndex(of: ":"),
                      localHosts.contains(String(value[..<colon])),
                      let port = Int(value[value.index(after: colon)...]),
                      (1024..<ephemeralStart).contains(port),
                      !command.isEmpty, !ignoredCommands.contains(command), !isDesktopApp(command),
                      ports[port] == nil else { continue }
                ports[port] = command
            default:
                continue
            }
        }
        return ports.keys.sorted().prefix(limit).map { ListeningPort(port: $0, command: ports[$0]!) }
    }

    /// What capture mode shows instead of the owner's real listeners; lsof never runs there.
    static let captureSample = [
        ListeningPort(port: 3000, command: "node"),
        ListeningPort(port: 5173, command: "vite"),
        ListeningPort(port: 8080, command: "api-server")
    ]

    /// Lists this user's listening TCP ports. Blocking; call it off the main thread.
    static func scan(captureMode: Bool = CaptureMode.isOn) -> [ListeningPort] {
        if captureMode { return captureSample }
        guard let data = runProcessWithTimeout(
            executablePath: "/usr/sbin/lsof",
            arguments: ["-nP", "-iTCP", "-sTCP:LISTEN", "-a", "-u", String(getuid()), "-Fpcn"],
            commandTimeout: 3
        ), let output = String(data: data, encoding: .utf8) else { return [] }
        return parse(output)
    }
}
