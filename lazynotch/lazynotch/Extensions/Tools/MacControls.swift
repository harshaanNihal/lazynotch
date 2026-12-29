import AppKit
import AudioToolbox
import CoreAudio

/// The Mac's sound devices, through Core Audio.
nonisolated enum SoundDevices {
    struct Device: Identifiable, Equatable, Sendable {
        let id: AudioDeviceID
        let name: String
    }

    static func current(input: Bool) -> AudioDeviceID? {
        var id = AudioDeviceID(0)
        let ok = read(AudioObjectID(kAudioObjectSystemObject), input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice, into: &id)
        return ok && id != kAudioObjectUnknown ? id : nil
    }

    static func outputs() -> [Device] {
        var address = address(kAudioHardwarePropertyDevices)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.prefix(Int(size) / MemoryLayout<AudioDeviceID>.size).compactMap { id in
            var streams = self.address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput), size: UInt32 = 0
            var canBeDefault: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &size) == noErr, size > 0,
                  read(id, kAudioDevicePropertyDeviceCanBeDefaultDevice, kAudioObjectPropertyScopeOutput, into: &canBeDefault), canBeDefault == 1,
                  let name = name(of: id) else { return nil }
            return Device(id: id, name: name)
        }
    }

    static func use(output id: AudioDeviceID) -> Bool {
        write(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDefaultOutputDevice, value: id)
    }

    /// nil when the device has no volume of its own, as many HDMI screens don't.
    static func volume(_ id: AudioDeviceID, input: Bool = false) -> Double? {
        var value: Float32 = 0
        return read(id, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope(input), into: &value) ? Double(value) : nil
    }

    @discardableResult
    static func set(volume: Double, of id: AudioDeviceID, input: Bool = false) -> Bool {
        write(id, kAudioHardwareServiceDeviceProperty_VirtualMainVolume, scope(input), value: Float32(min(max(volume, 0), 1)))
    }

    static func isMuted(_ id: AudioDeviceID, input: Bool = false) -> Bool? {
        var value: UInt32 = 0
        return read(id, kAudioDevicePropertyMute, scope(input), into: &value) ? value == 1 : nil
    }

    @discardableResult
    static func set(muted: Bool, of id: AudioDeviceID, input: Bool = false) -> Bool {
        write(id, kAudioDevicePropertyMute, scope(input), value: UInt32(muted ? 1 : 0))
    }

    private static func name(of id: AudioDeviceID) -> String? {
        var name: Unmanaged<CFString>?
        guard read(id, kAudioObjectPropertyName, into: &name) else { return nil }
        return name?.takeRetainedValue() as String?
    }

    private static func scope(_ input: Bool) -> AudioObjectPropertyScope { input ? kAudioObjectPropertyScopeInput : kAudioObjectPropertyScopeOutput }

    private static func address(_ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: kAudioObjectPropertyElementMain)
    }

    private static func read<T>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal, into value: inout T) -> Bool {
        var address = address(selector, scope), size = UInt32(MemoryLayout<T>.size)
        guard AudioObjectHasProperty(id, &address) else { return false }
        return withUnsafeMutablePointer(to: &value) { AudioObjectGetPropertyData(id, &address, 0, nil, &size, $0) } == noErr
    }

    private static func write<T>(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector, _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal, value: T) -> Bool {
        var address = address(selector, scope), settable: DarwinBoolean = false
        guard AudioObjectHasProperty(id, &address), AudioObjectIsPropertySettable(id, &address, &settable) == noErr, settable.boolValue else { return false }
        return withUnsafePointer(to: value) { AudioObjectSetPropertyData(id, &address, 0, nil, UInt32(MemoryLayout<T>.size), $0) } == noErr
    }
}

/// The built-in screen's brightness. macOS has no public call for it, so this asks the system's own framework and
/// gives nil where that is missing or there is no built-in screen.
nonisolated enum ScreenBrightness {
    private typealias Get = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias Set = @convention(c) (CGDirectDisplayID, Float) -> Int32
    private static let calls: (get: Get, set: Set)? = {
        guard let library = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY),
              let get = dlsym(library, "DisplayServicesGetBrightness"), let set = dlsym(library, "DisplayServicesSetBrightness") else { return nil }
        return (unsafeBitCast(get, to: Get.self), unsafeBitCast(set, to: Set.self))
    }()

    private static var screen: CGDirectDisplayID? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 16), count: UInt32 = 0
        guard CGGetOnlineDisplayList(16, &ids, &count) == .success else { return nil }
        return ids.prefix(Int(count)).first { CGDisplayIsBuiltin($0) != 0 && CGDisplayIsActive($0) != 0 }
    }

    static func read() -> Double? {
        var value: Float = 0
        guard let screen, let calls, calls.get(screen, &value) == 0 else { return nil }
        return Double(value)
    }

    static func set(_ value: Double) {
        guard let screen, let calls else { return }
        _ = calls.set(screen, Float(min(max(value, 0), 1)))
    }
}

/// Keeps the Mac and its screen awake until a time, or until it is switched off.
@MainActor
@Observable
final class StayAwake {
    static let shared: StayAwake = {
        isCreated = true
        return StayAwake()
    }()
    private(set) static var isCreated = false
    static func stopIfCreated() { if isCreated { shared.stop() } }

    nonisolated deinit {}

    private(set) var isOn = false
    /// nil while on means until it is switched off.
    private(set) var until: Date?
    @ObservationIgnored private var activity: NSObjectProtocol?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var wake: NSObjectProtocol?

    func start(minutes: Int?, now: Date = Date()) {
        stop()
        activity = ProcessInfo.processInfo.beginActivity(options: [.idleSystemSleepDisabled, .idleDisplaySleepDisabled], reason: "lazyNotch: keep awake")
        isOn = true
        guard let minutes else { return }
        let end = now.addingTimeInterval(Double(minutes) * 60)
        until = end
        // A timer stands still while the Mac sleeps with its lid closed.
        wake = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer = Timer.scheduledTimer(withTimeInterval: end.timeIntervalSince(now), repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.stop() } }
    }

    func check(now: Date = Date()) {
        if let until, until <= now { stop() }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        if let wake { NSWorkspace.shared.notificationCenter.removeObserver(wake) }
        wake = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        isOn = false
        until = nil
    }
}
