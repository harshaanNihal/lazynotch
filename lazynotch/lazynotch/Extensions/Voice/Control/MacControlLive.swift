import AppKit
import Carbon.HIToolbox

/// The store's real surroundings.
extension MacControlStore.Environment {
    static var live: Self {
        let panel = MacControlPanel()
        return Self(
            access: MacControlAccessibility(),
            key: { KeychainManager.getClaudeAPIKey() },
            ask: { try await MacControlClient.live.ask(key: $0, system: $1, user: $2) },
            isOn: {
                UserDefaults.standard.bool(forKey: MacControlStore.switchKey) && ExtensionID.voice.isOn(in: .standard)
            },
            isSecureInput: { IsSecureEventInputEnabled() },
            frontApp: {
                guard let app = NSWorkspace.shared.frontmostApplication, let bundle = app.bundleIdentifier else { return nil }
                return MacControlApp(pid: app.processIdentifier, bundle: bundle, name: app.localizedName ?? bundle)
            },
            appCommand: MacControlApps.run,
            language: { bundle in
                UserDefaults(suiteName: bundle)?.stringArray(forKey: "AppleLanguages")?.first
                    ?? Locale.preferredLanguages.first ?? ""
            },
            // Hardware only, so the characters typed into Mail's body never count as the user's.
            secondsSinceOtherInput: { VoiceKeyMonitor.secondsSinceOtherInput(.hidSystemState) },
            isChordDown: { VoiceKeyMonitor.isDown(.option) && VoiceKeyMonitor.isDown(.command) },
            defaults: .standard,
            now: { Date() },
            sleep: { try await Task.sleep(for: $0) },
            setEscape: { VoiceEscapeKey.shared.set($0) },
            present: { panel.present($0) },
            highlight: { panel.highlight($0) }
        )
    }
}

/// "Open" and "close", which need no model. Close is a normal quit, so the app can still ask about unsaved work.
@MainActor
enum MacControlApps {
    private static let folders = [
        "/Applications", "/Applications/Utilities", "/System/Applications", "/System/Applications/Utilities",
        NSHomeDirectory() + "/Applications",
    ]
    /// Never quit by voice.
    private static let kept = ["com.apple.finder", Bundle.main.bundleIdentifier]

    static func run(isOpen: Bool, name: String) -> String? {
        func matches(_ other: String) -> Bool { other.compare(name, options: .caseInsensitive) == .orderedSame }
        if isOpen {
            let found = folders.flatMap { folder in
                (try? FileManager.default.contentsOfDirectory(atPath: folder))?
                    .filter { $0.hasSuffix(".app") }
                    .map { URL(fileURLWithPath: folder).appendingPathComponent($0) } ?? []
            }.filter { url in
                matches(url.deletingPathExtension().lastPathComponent)
                    || matches(FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
            }
            guard found.count == 1 else { return nil }
            NSWorkspace.shared.openApplication(at: found[0], configuration: NSWorkspace.OpenConfiguration())
            return name
        }
        let running = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && !kept.contains($0.bundleIdentifier) && matches($0.localizedName ?? "")
        }
        guard running.count == 1 else { return nil }
        running[0].terminate()
        return running[0].localizedName ?? name
    }
}
