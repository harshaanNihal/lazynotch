import AppKit
import AVFoundation
import os.log

private let logger = Logger(subsystem: "com.lazynotch.app", category: "SoundService")

@MainActor
@Observable
final class SoundService {
    static let shared = SoundService()

    private static let cooldown: TimeInterval = 2.0
    @ObservationIgnored
    private var lastSoundTimes: [ProviderSessionKey: Date] = [:]
    @ObservationIgnored
    private var activeCustomPlayers: [UUID: AVAudioPlayer] = [:]

    private init() {}

    /// Which sound a moment plays: a finished turn uses its own choice when one is set, everything else the main one.
    static func selection(finished: Bool, main: NotificationSoundSelection, finishedChoice: NotificationSoundSelection?) -> NotificationSoundSelection {
        guard finished, let finishedChoice else { return main }
        return finishedChoice
    }

    /// Only asks which app is in front when the setting could silence the sound.
    static func isSilencedByTerminal(quietWhenTerminalFocused: Bool, isTerminalFocused: () -> Bool) -> Bool {
        quietWhenTerminalFocused && isTerminalFocused()
    }

    /// Whether to play is `AttentionPolicy`'s call; this keeps only the per-session repeat cooldown.
    func playNotificationSound(sessionKey: ProviderSessionKey, finished: Bool = false) {
        let selection = Self.selection(
            finished: finished,
            main: AppSettings.notificationSoundSelection,
            finishedChoice: AppSettings.finishedNotificationSoundSelection
        )

        let now = Date()
        if let lastPlayed = lastSoundTimes[sessionKey],
           now.timeIntervalSince(lastPlayed) < Self.cooldown {
            return
        }

        lastSoundTimes[sessionKey] = now
        playSound(selection)
    }

    func clearCooldown(for sessionKey: ProviderSessionKey) {
        lastSoundTimes.removeValue(forKey: sessionKey)
    }

    /// For alerts not tied to a session, such as a watched local service going down. Silent when muted or quiet.
    func playAlertSound() {
        let selection = AppSettings.notificationSoundSelection
        guard !CallQuiet.shared.isQuiet, !AppSettings.isMuted, selection != .system(.none) else { return }
        playSound(selection)
    }

    /// The end of a Focus run. It ignores Mute, as it always has, but not quiet.
    func playFocusChime() {
        guard !CallQuiet.shared.isQuiet else { return }
        playSound(.system(.glass))
    }

    func previewSound(_ selection: NotificationSoundSelection) {
        playSound(selection)
    }

    // Tests drive real stop and permission events through the app; they must not chime on the developer's Mac.
    private static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    /// What was last asked to play, so tests can see it without a sound.
    private(set) var lastRequested: NotificationSoundSelection?

    private func playSound(_ selection: NotificationSoundSelection) {
        lastRequested = selection
        guard !Self.isRunningTests else { return }
        switch selection {
        case .system(let sound):
            guard let soundName = sound.soundName else { return }
            playSystemSound(named: soundName)
        case .custom(let id):
            guard let customSound = AppSettings.customNotificationSounds.first(where: { $0.id == id }) else {
                logger.warning("Custom sound not found: \(id.uuidString, privacy: .public)")
                return
            }
            let url = AppSettings.customNotificationSoundURL(for: customSound)
            playCustomSound(url: url)
        }
    }

    private func playSystemSound(named soundName: String) {
        guard let nsSound = NSSound(named: NSSound.Name(soundName)) else {
            logger.warning("Sound not found: \(soundName, privacy: .public)")
            return
        }
        nsSound.play()
    }

    private func playCustomSound(url: URL) {
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            let playbackID = UUID()
            activeCustomPlayers[playbackID] = player
            player.play()

            let nanoseconds = UInt64((max(player.duration, 0.1) + 0.5) * 1_000_000_000)
            Task { [weak self, weak player] in
                try? await Task.sleep(nanoseconds: nanoseconds)
                guard let self,
                      let player,
                      self.activeCustomPlayers[playbackID] === player else {
                    return
                }
                self.activeCustomPlayers[playbackID] = nil
            }
        } catch {
            logger.warning("Failed to play custom sound: \(error.localizedDescription, privacy: .public)")
        }
    }
}
