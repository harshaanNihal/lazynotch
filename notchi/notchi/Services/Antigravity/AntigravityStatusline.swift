import Foundation

/// The opt-in link to the Antigravity CLI's statusline: points its `statusLine.command` at a relay script
/// that records the payload for NotchDeck, then runs whatever statusline the user had.
/// Only the `statusLine` key of `~/.gemini/antigravity-cli/settings.json` is ever changed, after a backup.
nonisolated struct AntigravityStatusline {
    enum StatuslineError: LocalizedError {
        case notAvailable
        case unreadableSettings
        case unexpectedStatusLine
        case needsCommandLineTools

        var errorDescription: String? {
            switch self {
            case .notAvailable: "Antigravity CLI not found"
            case .unreadableSettings: "settings.json is not valid JSON"
            case .unexpectedStatusLine: "settings.json has an unexpected statusLine"
            case .needsCommandLineTools: "Needs Xcode Command Line Tools"
            }
        }
    }

    private static let statusLineKey = "statusLine"
    private static let previousDefaultsKey = "antigravityPreviousStatusLine"
    private static let writingOptions: JSONSerialization.WritingOptions = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]

    let home: URL
    /// NotchDeck's relay folder (`~/.notchdeck`).
    let supportDirectory: URL
    let defaults: UserDefaults

    init(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        supportDirectory: URL = Self.defaultSupportDirectory,
        defaults: UserDefaults = .standard
    ) {
        self.home = home
        self.supportDirectory = supportDirectory
        self.defaults = defaults
    }

    /// `~/.notchdeck`: a path without spaces, so `statusLine.command` works whether agy runs it through a
    /// shell or execs it directly (unverified which), and the user's own statusline keeps working either way.
    static var defaultSupportDirectory: URL {
        URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".notchdeck", isDirectory: true)
    }

    var configDirectory: URL { home.appendingPathComponent(".gemini/antigravity-cli", isDirectory: true) }
    var settingsURL: URL { configDirectory.appendingPathComponent("settings.json") }
    var backupURL: URL { configDirectory.appendingPathComponent("settings.json.notchdeck-backup") }
    var relayURL: URL { supportDirectory.appendingPathComponent("agy-statusline.py") }
    var previousURL: URL { supportDirectory.appendingPathComponent("agy-statusline-previous.json") }
    var dataDirectory: URL { supportDirectory.appendingPathComponent("antigravity", isDirectory: true) }
    var lastStatusURL: URL { dataDirectory.appendingPathComponent("last-status.json") }
    var samplesURL: URL { dataDirectory.appendingPathComponent("samples.jsonl") }

    /// What `statusLine.command` holds while connected: the bare path, quoted only if it ever contains whitespace.
    var relayCommand: String {
        relayURL.path.contains(where: \.isWhitespace) ? HookFile.shellQuote(relayURL.path) : relayURL.path
    }

    var isAvailable: Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: configDirectory.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    /// Brings a connected user's relay up to this build's version (an app update otherwise keeps the old script).
    func refreshRelayIfInstalled() {
        guard isInstalled else { return }
        try? createPrivateDirectories()
        try? HookFile.writeScriptIfNeeded(Data(Self.relayScript.utf8), to: relayURL)
    }

    var isInstalled: Bool {
        guard let settings = try? readSettings(), let current = settings[Self.statusLineKey] as? [String: Any] else { return false }
        return current["command"] as? String == relayCommand
    }

    /// The relay runs on the system python3, which is only a stub until the Command Line Tools are installed.
    private static var hasCommandLineTools: Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcode-select")
        process.arguments = ["-p"]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return false }
        process.waitUntilExit()
        return process.terminationStatus == 0
    }

    /// Owner-only: the folders hold session ids and token counts.
    private func createPrivateDirectories() throws {
        for url in [supportDirectory, dataDirectory] {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: url.path)
        }
    }

    func install() throws {
        guard isAvailable else { throw StatuslineError.notAvailable }
        guard Self.hasCommandLineTools else { throw StatuslineError.needsCommandLineTools }
        var settings = try readSettings()
        let current = try currentStatusLine(in: settings)
        if current?["command"] as? String != relayCommand {
            // Backup and previous statusLine are taken once, from the user's own file, never from our edit.
            if FileManager.default.fileExists(atPath: settingsURL.path) {
                try? FileManager.default.removeItem(at: backupURL)
                try FileManager.default.copyItem(at: settingsURL, to: backupURL)
            }
            try savePrevious(current)
        }
        try createPrivateDirectories()
        try HookFile.writeScriptIfNeeded(Data(Self.relayScript.utf8), to: relayURL)
        var next = current ?? ["type": "command", "stack_with_default": true]
        next["enabled"] = true
        next["command"] = relayCommand
        settings[Self.statusLineKey] = next
        try writeSettings(settings)
    }

    /// Puts back only `statusLine.command`, so keys the user set meanwhile survive; removes the key when there
    /// was no statusLine. The relay and sidecar stay: agy may rewrite settings.json and bring the relay back,
    /// and it then keeps chaining to the user's own command. Only a full uninstall deletes them.
    func disconnect() throws {
        var settings = try readSettings()
        guard var current = try? currentStatusLine(in: settings), current["command"] as? String == relayCommand else { return }
        if let previous = loadPrevious() {
            current["command"] = previous["command"]
            settings[Self.statusLineKey] = current
        } else {
            settings.removeValue(forKey: Self.statusLineKey)
        }
        try writeSettings(settings)
    }

    /// The pre-connect copy of settings.json; the caller removes it only after `disconnect` succeeded.
    func removeBackup() {
        try? FileManager.default.removeItem(at: backupURL)
    }

    // MARK: - settings.json

    /// A missing or blank file reads as no settings; anything unparsable throws, so it is never overwritten.
    private func readSettings() throws -> [String: Any] {
        guard let data = try? Data(contentsOf: settingsURL), !HookFile.isBlank(data) else { return [:] }
        guard let settings = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw StatuslineError.unreadableSettings
        }
        return settings
    }

    private func currentStatusLine(in settings: [String: Any]) throws -> [String: Any]? {
        guard let value = settings[Self.statusLineKey] else { return nil }
        guard let statusLine = value as? [String: Any] else { throw StatuslineError.unexpectedStatusLine }
        return statusLine
    }

    private func writeSettings(_ settings: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: settings, options: Self.writingOptions)
        try HookFile.writeConfig(data, to: settingsURL)
    }

    // MARK: - the user's own statusLine

    /// Kept in the sidecar the relay reads to chain, and in defaults in case the sidecar goes missing.
    private func savePrevious(_ statusLine: [String: Any]?) throws {
        guard let statusLine else {
            try? FileManager.default.removeItem(at: previousURL)
            defaults.removeObject(forKey: Self.previousDefaultsKey)
            return
        }
        let data = try JSONSerialization.data(withJSONObject: statusLine, options: Self.writingOptions)
        try FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        try data.write(to: previousURL, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: previousURL.path)
        defaults.set(data, forKey: Self.previousDefaultsKey)
    }

    private func loadPrevious() -> [String: Any]? {
        let data = (try? Data(contentsOf: previousURL)) ?? defaults.data(forKey: Self.previousDefaultsKey)
        return data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
    }

    // MARK: - relay

    /// Never fails loudly: on any error it exits quietly and prints nothing of its own.
    /// Stores only the fields NotchDeck reads, never the payload's email, cwd or transcript path.
    static let relayScript = #"""
        #!/usr/bin/python3 -I
        # NotchDeck relay for the Antigravity CLI statusline. Turning Antigravity off in NotchDeck stops recording;
        # the script then stays as a harmless pass-through to your own statusline until NotchDeck is uninstalled.
        import json, os, subprocess, sys, time

        os.umask(0o077)
        CAP = 5 * 1024 * 1024
        HERE = os.path.dirname(os.path.realpath(__file__))
        DATA = os.path.join(HERE, "antigravity")

        def write_atomic(path, data):
            tmp = "%s.%d.tmp" % (path, os.getpid())
            with open(tmp, "wb") as f:
                f.write(data)
            os.replace(tmp, path)

        def record(raw):
            payload = json.loads(raw)
            if not isinstance(payload, dict):
                return
            window = payload.get("context_window") or {}
            # agy sends a blank session id until the first prompt, but the quota is already there.
            session = payload.get("session_id") or payload.get("conversation_id")
            quota = payload.get("quota")
            if not session and not isinstance(quota, dict):
                return  # not a real agy refresh (empty or partial payload): record nothing
            name = (payload.get("model") or {}).get("display_name")
            tokens = [window.get("total_input_tokens"), window.get("total_output_tokens")]
            os.makedirs(DATA, mode=0o700, exist_ok=True)
            write_atomic(os.path.join(DATA, "last-status.json"), json.dumps({
                "session_id": session or None, "model": {"display_name": name},
                "context_window": {"total_input_tokens": tokens[0], "total_output_tokens": tokens[1]},
                "quota": quota, "plan_tier": payload.get("plan_tier"),
            }).encode())
            # Token samples need a session to measure growth against, and real counts.
            if not session or not all(isinstance(t, int) for t in tokens):
                return
            # Last totals per session, so interleaved sessions don't defeat the skip below.
            state = os.path.join(DATA, "session-totals.json")
            try:
                with open(state, "rb") as f:
                    seen = json.loads(f.read())
            except Exception:
                seen = {}
            if not isinstance(seen, dict):
                seen = {}
            key = str(session)
            if seen.get(key) == tokens:
                return
            seen.pop(key, None)
            seen[key] = tokens
            if len(seen) > 200:
                seen = dict(list(seen.items())[-100:])
            write_atomic(state, json.dumps(seen).encode())
            line = {"t": int(time.time()), "session_id": session, "model": name, "in": tokens[0], "out": tokens[1]}
            samples = os.path.join(DATA, "samples.jsonl")
            try:
                if os.path.getsize(samples) > CAP:
                    os.replace(samples, samples + ".1")
            except OSError:
                pass
            with open(samples, "a") as f:
                f.write(json.dumps(line, separators=(",", ":")) + "\n")

        def chain(raw):
            if os.environ.get("NOTCHDECK_RELAY"):
                return
            with open(os.path.join(HERE, "agy-statusline-previous.json")) as f:
                command = json.load(f).get("command")
            if command and os.path.realpath(command.strip()) != os.path.realpath(__file__):
                done = subprocess.run(command, shell=True, input=raw, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                      timeout=5, env=dict(os.environ, NOTCHDECK_RELAY="1"))
                sys.stdout.buffer.write(done.stdout)

        try:
            raw = sys.stdin.buffer.read()
        except Exception:
            sys.exit(0)
        for step in (record, chain):
            try:
                step(raw)
            except Exception:
                pass
        sys.exit(0)
        """#
}
