import CoreAudio
import SwiftUI

/// Volume, sound output, brightness, the microphone and keep awake.
struct ControlsCard: View {
    /// What the Mac says now, read off the main thread: a Bluetooth device can take a moment to answer.
    nonisolated struct Reading: Equatable, Sendable {
        var output: SoundDevices.Device?
        var outputs: [SoundDevices.Device] = []
        var volume: Double?
        var isMuted: Bool?
        var microphone: AudioDeviceID?
        var isMicrophoneOff: Bool?
        var brightness: Double?

        static let sample = Reading(
            output: .init(id: 1, name: "MacBook Pro Speakers"), outputs: [.init(id: 1, name: "MacBook Pro Speakers"), .init(id: 2, name: "Headphones")],
            volume: 0.55, isMuted: false, microphone: 3, isMicrophoneOff: false, brightness: 0.8
        )

        @concurrent static func now() async -> Reading {
            let outputs = SoundDevices.outputs(), id = SoundDevices.current(input: false), microphone = SoundDevices.current(input: true)
            return Reading(
                output: outputs.first { $0.id == id }, outputs: outputs, volume: id.flatMap { SoundDevices.volume($0) }, isMuted: id.flatMap { SoundDevices.isMuted($0) },
                microphone: microphone, isMicrophoneOff: microphone.flatMap { SoundDevices.isMuted($0, input: true) }, brightness: ScreenBrightness.read()
            )
        }
    }

    @State private var reading = Reading()
    /// Set while a slider is dragged, so a reading from before the drag doesn't pull it back.
    @State private var touched = Date.distantPast
    @State private var writes = LatestWrites()
    private let awake = StayAwake.shared
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        ToolFrame(title: "Controls", icon: "slider.horizontal.3", trailing: { EmptyView() }) {
            VStack(alignment: .leading, spacing: 3 * panelScale) {
                sound
                if let brightness = reading.brightness {
                    slider("sun.max.fill", label: "Brightness", value: brightness) { value in
                        reading.brightness = value
                        writes.send("brightness") { ScreenBrightness.set(value) }
                    }
                }
                if let isOff = reading.isMicrophoneOff, let microphone = reading.microphone {
                    switchRow(isOff ? "mic.slash.fill" : "mic.fill", "Microphone", isOn: !isOff) {
                        touched = Date()
                        Task { if await LatestWrites.run({ SoundDevices.set(muted: !isOff, of: microphone, input: true) }) { reading.isMicrophoneOff = !isOff } }
                    }
                }
                keepAwake
            }
            // The icons' 24 pt targets reach past the card's edge, so the drawings line up with the title's.
            .padding(.leading, -5 * panelScale)
        }
        .task {
            guard !CaptureMode.isOn else { return reading = .sample }
            while !Task.isCancelled {
                let now = await Reading.now()
                if Date().timeIntervalSince(touched) > 1, now != reading { reading = now }
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }

    @ViewBuilder
    private var sound: some View {
        if let output = reading.output {
            if let volume = reading.volume {
                let isMuted = reading.isMuted == true
                HStack(spacing: 4 * panelScale) {
                    ToolIconButton(symbol: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill", label: isMuted ? String(localized: "Unmute") : String(localized: "Mute")) {
                        touched = Date()
                        Task { if await LatestWrites.run({ SoundDevices.set(muted: !isMuted, of: output.id) }) { reading.isMuted = !isMuted } }
                    }
                    ToolSlider(label: "Volume", value: volume, isSilent: isMuted) { value in
                        touched = Date()
                        reading.volume = value
                        writes.send("volume") { SoundDevices.set(volume: value, of: output.id) }
                        guard isMuted else { return }
                        reading.isMuted = false
                        writes.send("mute") { SoundDevices.set(muted: false, of: output.id) }
                    }
                }
            }
            row("hifispeaker.fill", "Output") {
                Menu {
                    ForEach(reading.outputs) { device in
                        Button {
                            touched = Date()
                            Task { if await LatestWrites.run({ SoundDevices.use(output: device.id) }) { reading.output = device } }
                        } label: {
                            if device.id == output.id { Label(device.name, systemImage: "checkmark") } else { Text(verbatim: device.name) }
                        }
                    }
                } label: {
                    menuLabel(Text(verbatim: output.name))
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .accessibilityLabel("Sound output")
                .accessibilityValue(Text(verbatim: output.name))
            }
        }
    }

    private var keepAwake: some View {
        row(awake.isOn ? "cup.and.saucer.fill" : "cup.and.saucer", "Keep awake") {
            Menu {
                if awake.isOn { Button("Off") { awake.stop() } }
                Button("30 minutes") { awake.start(minutes: 30) }
                Button("1 hour") { awake.start(minutes: 60) }
                Button("3 hours") { awake.start(minutes: 180) }
                Button("Until I turn it off") { awake.start(minutes: nil) }
            } label: {
                menuLabel(awakeState, isOn: awake.isOn)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .accessibilityLabel("Keep awake")
            .accessibilityValue(awakeState)
        }
    }

    private var awakeState: Text {
        guard awake.isOn else { return Text("Off") }
        return awake.until.map { Text("Until \($0.formatted(date: .omitted, time: .shortened))") } ?? Text("On")
    }

    private func menuLabel(_ text: Text, isOn: Bool = false) -> some View {
        HStack(spacing: 4 * panelScale) {
            text.lineLimit(1).truncationMode(.middle)
            Image(systemName: "chevron.up.chevron.down").panelIcon(size: 8, weight: .semibold)
        }
        .panelFont(size: 12, weight: .medium)
        .foregroundColor(isOn ? NightPalette.glowInk : TerminalColors.primaryText)
        .frame(minHeight: 24 * panelScale)
        .contentShape(Rectangle())
    }

    private func row(_ symbol: String, _ title: LocalizedStringKey, @ViewBuilder trailing: () -> some View) -> some View {
        HStack(spacing: 4 * panelScale) {
            icon(symbol)
            Text(title).panelFont(size: 12).foregroundColor(TerminalColors.secondaryText).lineLimit(1).fixedSize()
            Spacer(minLength: 8 * panelScale)
            trailing()
        }
        .frame(minHeight: 26 * panelScale)
    }

    private func switchRow(_ symbol: String, _ title: LocalizedStringKey, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            row(symbol, title) { ToggleSwitch(isOn: isOn) }.contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(Text(title))
        .accessibilityValue(isOn ? Text("On") : Text("Off"))
        .accessibilityAddTraits(.isToggle)
    }

    private func slider(_ symbol: String, label: LocalizedStringKey, value: Double, set: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 4 * panelScale) {
            icon(symbol)
            ToolSlider(label: label, value: value) { touched = Date(); set($0) }
        }
    }

    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol).panelIcon(size: 11, weight: .medium).foregroundColor(TerminalColors.secondaryText)
            .frame(width: 24 * panelScale, height: 24 * panelScale).accessibilityHidden(true)
    }
}

/// Changes to the Mac, off the main thread because a Bluetooth device can take a moment. While one runs, only the newest
/// of each kind waits, so a drag doesn't queue up every step.
@MainActor
final class LatestWrites {
    private var waiting: [String: @Sendable () -> Void] = [:]
    private var isRunning = false

    nonisolated deinit {}

    func send(_ kind: String, _ write: @escaping @Sendable () -> Void) {
        waiting[kind] = write
        guard !isRunning else { return }
        isRunning = true
        Task {
            while let next = waiting.popFirst() { await Self.run(next.value) }
            isRunning = false
        }
    }

    @concurrent nonisolated static func run<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T { work() }
}

/// A slider in the theme's colours. The arrow keys and VoiceOver move it by a sixteenth, as the Mac's own keys do.
struct ToolSlider: View {
    let label: LocalizedStringKey
    let value: Double
    /// Drawn and read as zero, while a step still starts from the value.
    var isSilent = false
    let set: (Double) -> Void
    @FocusState private var isFocused: Bool
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let shown = isSilent ? 0 : value
        GeometryReader { area in
            let knob = 14 * panelScale, room = max(area.size.width - knob, 1)
            ZStack(alignment: .leading) {
                Capsule().fill(NightPalette.slateDeep).frame(height: 5 * panelScale)
                Capsule().fill(NightPalette.glowInk).frame(width: knob / 2 + room * shown, height: 5 * panelScale)
                Circle().fill(NightPalette.ink).frame(width: knob, height: knob)
                    .overlay(Circle().strokeBorder(NightPalette.glowInk, lineWidth: isFocused ? 2 : 0))
                    .offset(x: room * shown)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { set(min(max(($0.location.x - knob / 2) / room, 0), 1)) })
        }
        .frame(height: 24 * panelScale)
        .focusable()
        .focusEffectDisabled()
        .focused($isFocused)
        .onKeyPress(.leftArrow) { step(-1); return .handled }
        .onKeyPress(.rightArrow) { step(1); return .handled }
        .accessibilityElement()
        .accessibilityLabel(Text(label))
        .accessibilityValue(Text(shown, format: .percent.precision(.fractionLength(0))))
        .accessibilityAdjustableAction { step($0 == .increment ? 1 : -1) }
    }

    private func step(_ by: Double) { set(min(max(value + by / 16, 0), 1)) }
}
