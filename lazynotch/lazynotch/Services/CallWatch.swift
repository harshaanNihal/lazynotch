import CoreAudio
import Darwin
import Foundation

/// A process that has the microphone running.
nonisolated struct MicUser: Equatable {
    var pid: pid_t
    /// The outermost app that holds the process, else the process's own ID (system helpers have no app).
    var bundleID: String
}

/// Which microphone users are a call. An allow list, so dictation apps and lazyNotch never count.
nonisolated enum CallApps {
    static let bundleIDs: Set<String> = [
        "us.zoom.xos",
        "com.microsoft.teams2", "com.microsoft.teams",
        "com.apple.FaceTime", "com.apple.avconferenced",   // FaceTime's audio runs in the daemon
        "com.tinyspeck.slackmacgap",
        "com.hnc.Discord",
        "Cisco-Systems.Spark", "com.webex.meetingmanager",
        "com.apple.Safari", "com.apple.WebKit.GPU",        // Safari captures in WebKit's helper
        "com.google.Chrome", "com.microsoft.edgemac", "org.mozilla.firefox",
        "company.thebrowser.Browser", "com.brave.Browser",
    ]

    static func isCall(_ users: [MicUser], ownPID: pid_t) -> Bool {
        users.contains { $0.pid != ownPID && bundleIDs.contains($0.bundleID) }
    }

    /// "…/Google Chrome.app/Contents/…/Helper.app/…" -> "…/Google Chrome.app"; nil outside any app.
    static func outerApp(ofExecutable path: String) -> String? {
        path.range(of: ".app/").map { String(path[..<$0.lowerBound]) + ".app" }
    }
}

/// Reads CoreAudio's process list. It reads flags only: no device is opened and nothing is recorded.
nonisolated enum MicUse {
    static func processes() -> [AudioObjectID] {
        var address = address(kAudioHardwarePropertyProcessObjectList)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var objects = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &objects) == noErr else { return [] }
        return Array(objects.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }

    static func users() -> [MicUser] {
        processes().compactMap { object in
            guard read(object, kAudioProcessPropertyIsRunningInput, UInt32(0)) != 0 else { return nil }
            let pid = read(object, kAudioProcessPropertyPID, pid_t(0))
            var path = [CChar](repeating: 0, count: 4096)
            let app = proc_pidpath(pid, &path, UInt32(path.count)) > 0
                ? CallApps.outerApp(ofExecutable: String(cString: path)).flatMap { Bundle(path: $0)?.bundleIdentifier }
                : nil
            let own = read(object, kAudioProcessPropertyBundleID, nil as Unmanaged<CFString>?)?.takeRetainedValue() as String?
            return MicUser(pid: pid, bundleID: app ?? own ?? "")
        }
    }

    static func listen(_ on: Bool, to object: AudioObjectID, _ selector: AudioObjectPropertySelector) {
        var address = address(selector)
        if on {
            AudioObjectAddPropertyListener(object, &address, micUseChanged, nil)
        } else {
            AudioObjectRemovePropertyListener(object, &address, micUseChanged, nil)
        }
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }

    private static func read<T>(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector, _ empty: T) -> T {
        var address = address(selector)
        var value = empty
        var size = UInt32(MemoryLayout<T>.size)
        let status = withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(object, &address, 0, nil, &size, $0) }
        return status == noErr ? value : empty
    }
}

/// CoreAudio calls this on its own thread.
private nonisolated let micUseChanged: AudioObjectPropertyListenerProc = { _, _, _, _ in
    DispatchQueue.main.async { MainActor.assumeIsolated { CallQuiet.shared.refresh() } }
    return noErr
}
