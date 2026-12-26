import CoreAudio
import Foundation
import Observation

/// Whether lazyNotch keeps names and sounds to itself: a call is on, or the user said so.
@MainActor
@Observable
final class CallQuiet {
    static let shared = CallQuiet()
    /// A mute can drop the microphone stream; quiet outlasts that.
    static let endDelay: TimeInterval = 10
    /// The listeners should report every change, but that is unproven for the input flag, and a missed call shows
    /// names on a shared screen. One flag read per audio process is cheap enough to repeat.
    private static let pollInterval: Duration = .seconds(5)
    private static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    var duringCalls: Bool {
        didSet {
            defaults.set(duringCalls, forKey: AppSettings.quietDuringCallsKey)
            if duringCalls {
                startWatching()
            } else {
                stopWatching()
                endCall()
            }
        }
    }
    /// "Quiet now". Not saved: a relaunch turns it off.
    var quietNow = false { didSet { revealed = false } }
    /// "Show" was pressed; lasts until the panel closes.
    var revealed = false
    private(set) var inCall = false
    /// "Not in a call", until this call's microphone use ends.
    private(set) var dismissed = false

    var isQuiet: Bool { quietNow || (duringCalls && inCall && !dismissed) }
    /// The panel's content is replaced.
    var isHidden: Bool { isQuiet && !revealed }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let micUsers: () -> [MicUser]
    @ObservationIgnored private var silentSince: Date?
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var listened: Set<AudioObjectID> = []

    init(defaults: UserDefaults = .standard, micUsers: @escaping () -> [MicUser] = MicUse.users) {
        self.defaults = defaults
        self.micUsers = micUsers
        duringCalls = defaults.object(forKey: AppSettings.quietDuringCallsKey) as? Bool ?? true
    }

    func notInACall() { dismissed = true }

    /// One reading of the microphone. Quiet starts at once and ends `endDelay` after the last call app lets go.
    func refresh(now: Date = Date()) {
        if pollTask != nil { listen(to: Set(MicUse.processes())) }
        guard duringCalls else { return }
        if CallApps.isCall(micUsers(), ownPID: ProcessInfo.processInfo.processIdentifier) {
            silentSince = nil
            if !inCall {
                revealed = false
                inCall = true
            }
        } else if inCall {
            let since = silentSince ?? now
            silentSince = since
            if now.timeIntervalSince(since) >= Self.endDelay { endCall() }
        }
    }

    private func endCall() {
        silentSince = nil
        inCall = false
        dismissed = false
        if !quietNow { revealed = false }
    }

    /// Only the shared instance may watch: CoreAudio's callback reports to it.
    func startWatching() {
        guard self === Self.shared, duringCalls, pollTask == nil, !CaptureMode.isOn, !Self.isRunningTests else { return }
        MicUse.listen(true, to: AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList)
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.refresh()
                try? await Task.sleep(for: Self.pollInterval, tolerance: .seconds(1))
            }
        }
    }

    private func stopWatching() {
        guard pollTask != nil else { return }
        pollTask?.cancel()
        pollTask = nil
        MicUse.listen(false, to: AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList)
        listen(to: [])
    }

    private func listen(to processes: Set<AudioObjectID>) {
        for gone in listened.subtracting(processes) { MicUse.listen(false, to: gone, kAudioProcessPropertyIsRunningInput) }
        for new in processes.subtracting(listened) { MicUse.listen(true, to: new, kAudioProcessPropertyIsRunningInput) }
        listened = processes
    }
}
