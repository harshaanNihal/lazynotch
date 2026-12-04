import Foundation

/// The opt-in link to the Antigravity CLI's statusline: points its `statusLine.command` at a relay script
/// that records the payload for NotchDeck, then runs whatever statusline the user had.
/// Only the `statusLine` key of `~/.gemini/antigravity-cli/settings.json` is ever changed, after a backup.
nonisolated struct AntigravityStatusline {
    enum StatuslineError: LocalizedError {
        case notAvailable
        case unreadableSettings
        case unexpectedStatusLine

        var errorDescription: String? {
            switch self {
            case .notAvailable: "Antigravity CLI not found"
            case .unreadableSettings: "settings.json is not valid JSON"
            case .unexpectedStatusLine: "settings.json has an unexpected statusLine"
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

    var isInstalled: Bool {
        guard let settings = try? readSettings(), let current = settings[Self.statusLineKey] as? [String: Any] else { return false }
        return current["command"] as? String == relayCommand
    }

    func install() throws {
        guard isAvailable else { throw StatuslineError.notAvailable }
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
        try FileManager.default.createDirectory(at: supportDirectory, withIntermediateDirectories: true)
        try HookFile.writeScriptIfNeeded(Data(Self.relayScript.utf8), to: relayURL)
        var next = current ?? ["type": "command", "enabled": true, "stack_with_default": true]
        next["command"] = relayCommand
        settings[Self.statusLineKey] = next
        try writeSettings(settings)
    }

    /// Puts the saved `statusLine` back exactly, or removes the key when there was none.
    func uninstall() throws {
        if var settings = try? readSettings(), let current = try? currentStatusLine(in: settings),
           current["command"] as? String == relayCommand {
            settings[Self.statusLineKey] = loadPrevious()
            try writeSettings(settings)
        }
        try? FileManager.default.removeItem(at: previousURL)
        try? FileManager.default.removeItem(at: relayURL)
        defaults.removeObject(forKey: Self.previousDefaultsKey)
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
        defaults.set(data, forKey: Self.previousDefaultsKey)
    }

    private func loadPrevious() -> [String: Any]? {
        let data = (try? Data(contentsOf: previousURL)) ?? defaults.data(forKey: Self.previousDefaultsKey)
        return data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
    }

    // MARK: - relay

    /// Never fails loudly: on any error it exits quietly and prints nothing of its own.
    static let relayScript = #"""
        #!/usr/bin/python3 -I
        # NotchDeck relay for the Antigravity CLI statusline. Turn Antigravity off in NotchDeck to remove it.
        import json, os, subprocess, sys, time

        CAP = 5 * 1024 * 1024
        HERE = os.path.dirname(os.path.realpath(__file__))
        DATA = os.path.join(HERE, "antigravity")

        def totals(p):
            w = p.get("context_window") or {}
            return (p.get("session_id"), w.get("total_input_tokens"), w.get("total_output_tokens"))

        def record(raw):
            payload = json.loads(raw)
            if not isinstance(payload, dict):
                return
            os.makedirs(DATA, exist_ok=True)
            last = os.path.join(DATA, "last-status.json")
            try:
                with open(last, "rb") as f:
                    old = json.loads(f.read())
            except Exception:
                old = None
            tmp = os.path.join(DATA, ".last-status.%d.tmp" % os.getpid())
            with open(tmp, "wb") as f:
                f.write(raw)
            os.replace(tmp, last)
            if isinstance(old, dict) and totals(old) == totals(payload):
                return
            session, tokens_in, tokens_out = totals(payload)
            line = {
                "t": int(time.time()), "session_id": session,
                "model": (payload.get("model") or {}).get("display_name"),
                "in": tokens_in, "out": tokens_out, "quota": payload.get("quota"),
            }
            samples = os.path.join(DATA, "samples.jsonl")
            try:
                if os.path.getsize(samples) > CAP:
                    os.replace(samples, samples + ".1")
            except OSError:
                pass
            with open(samples, "a") as f:
                f.write(json.dumps(line, separators=(",", ":")) + "\n")

        def chain(raw):
            with open(os.path.join(HERE, "agy-statusline-previous.json")) as f:
                command = json.load(f).get("command")
            if command:
                done = subprocess.run(command, shell=True, input=raw, stdout=subprocess.PIPE,
                                      stderr=subprocess.DEVNULL, timeout=15)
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
