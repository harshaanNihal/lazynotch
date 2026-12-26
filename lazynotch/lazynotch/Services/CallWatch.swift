import CoreAudio
import Darwin
import Foundation

/// A process that has the microphone running.
nonisolated struct MicUser: Hashable, Sendable {
    var pid: pid_t
    /// When the process started, so a reused pid is not taken for the same process.
    var started: UInt64 = 0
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
        "com.hnc.Discord", "com.hnc.DiscordPTB", "com.hnc.DiscordCanary",
        "Cisco-Systems.Spark", "com.webex.meetingmanager",
        "app.tuple.app",
        "net.whatsapp.WhatsApp",
        "ru.keepcoder.Telegram", "com.tdesktop.Telegram", "org.telegram.desktop",
        "org.whispersystems.signal-desktop",
        "com.tencent.xinWeChat", "com.tencent.meeting", "com.alibaba.DingTalkMac",
        "com.electron.lark", "com.larksuite.larkApp",
        "jp.naver.line.mac", "com.kakao.KakaoTalkMac", "com.vng.zalo",
        // Browsers: a web call runs in the browser.
        "com.apple.Safari", "com.apple.SafariTechnologyPreview",
        "com.apple.WebKit.GPU",                             // Safari captures in WebKit's helper
        "org.mozilla.firefox", "org.mozilla.firefoxdeveloperedition", "org.mozilla.nightly",
        "com.operasoftware.Opera", "com.operasoftware.OperaNext", "com.operasoftware.OperaDeveloper",
        "com.operasoftware.OperaGX",
        "company.thebrowser.Browser", "company.thebrowser.dia",
        "com.openai.atlas", "ai.perplexity.comet", "app.zen-browser.zen", "com.kagi.kagimacOS",
    ]

    /// Browsers whose channels and web apps add a dotted suffix: "com.google.Chrome.canary",
    /// "com.google.Chrome.app.<id>". Only at a dot, so "com.google.Chromeish" is not one.
    static let bundleIDFamilies = [
        "com.google.Chrome", "org.chromium.Chromium", "com.microsoft.edgemac", "com.brave.Browser", "com.vivaldi.Vivaldi",
    ]

    static func isCallApp(_ bundleID: String) -> Bool {
        bundleIDs.contains(bundleID) || bundleIDFamilies.contains { bundleID == $0 || bundleID.hasPrefix($0 + ".") }
    }

    /// The microphone users that are a call.
    static func callUsers(_ users: [MicUser], ownPID: pid_t) -> [MicUser] {
        users.filter { $0.pid != ownPID && isCallApp($0.bundleID) }
    }

    static func isCall(_ users: [MicUser], ownPID: pid_t) -> Bool {
        !callUsers(users, ownPID: ownPID).isEmpty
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
            return MicUser(pid: pid, started: startTime(of: pid), bundleID: app ?? own ?? "")
        }
    }

    /// Microseconds since 1970; 0 when it can't be read.
    private static func startTime(of pid: pid_t) -> UInt64 {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return 0 }
        return info.pbi_start_tvsec * 1_000_000 + info.pbi_start_tvusec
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
    DispatchQueue.main.async { MainActor.assumeIsolated { _ = CallQuiet.shared.refresh() } }
    return noErr
}
