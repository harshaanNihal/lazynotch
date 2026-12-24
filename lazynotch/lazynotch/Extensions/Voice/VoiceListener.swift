import AVFoundation
import Speech

/// The microphone turned into words. A protocol so the store's tests need no microphone and no macOS 26.
@MainActor
protocol VoiceListening: AnyObject {
    /// Throws when it can't start. `onFailure` reports a microphone that stops by itself.
    func start(
        onText: @escaping (String) -> Void,
        onLevel: @escaping @MainActor (Float) -> Void,
        onFailure: @escaping () -> Void
    ) async throws
    /// Releases the microphone at once, then returns the complete text.
    func finish() async -> String
    /// Releases the microphone and drops the text. Safe at any point, during `start` included.
    func cancel()
}

nonisolated struct VoiceUnavailable: LocalizedError {
    let errorDescription: String?
}

/// Apple's on-device transcription (`SpeechAnalyzer`). One per dictation.
@available(macOS 26, *)
final class VoiceListener: VoiceListening {
    private let language: String
    private let engine = AVAudioEngine()
    private var analyzer: SpeechAnalyzer?
    private var input: AsyncStream<AnalyzerInput>.Continuation?
    private var results: Task<String, Never>?
    private var deviceObserver: NSObjectProtocol?
    private var isTapped = false
    private var isCancelled = false

    /// `language` is a locale identifier, empty for the Mac's own.
    init(language: String) {
        self.language = language
    }

    /// The Mac's language when there is a model for it, else US English.
    static func locale(for language: String) async -> Locale {
        let wanted = language.isEmpty ? Locale.preferredLanguages.first ?? "en-US" : language
        return await SpeechTranscriber.supportedLocale(equivalentTo: Locale(identifier: wanted))
            ?? Locale(identifier: "en_US")
    }

    /// Fetches the language's model from Apple when it is missing, so a hold never waits for it.
    static func prepare(language: String) async {
        let transcriber = SpeechTranscriber(locale: await locale(for: language), preset: .progressiveTranscription)
        // Nil means there is nothing to install. A failure shows up on the next hold.
        try? await AssetInventory.assetInstallationRequest(supporting: [transcriber])?.downloadAndInstall()
    }

    func start(
        onText: @escaping (String) -> Void,
        onLevel: @escaping @MainActor (Float) -> Void,
        onFailure: @escaping () -> Void
    ) async throws {
        let transcriber = SpeechTranscriber(locale: await Self.locale(for: language), preset: .progressiveTranscription)
        guard let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            Task { [language] in await Self.prepare(language: language) }
            throw VoiceUnavailable(errorDescription: String(localized: "The speech model isn't ready yet. Try again in a moment."))
        }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let (stream, input) = AsyncStream.makeStream(of: AnalyzerInput.self)
        self.analyzer = analyzer
        self.input = input
        try await analyzer.start(inputSequence: stream)
        // Let go while starting: the microphone must not open. No await from here on, so a later cancel finds it.
        guard !isCancelled else {
            await analyzer.cancelAndFinishNow()
            throw CancellationError()
        }
        results = Task { [weak self] in
            var finals = ""
            var volatile = ""
            do {
                for try await result in transcriber.results {
                    let text = String(result.text.characters)
                    if result.isFinal {
                        finals += text
                        volatile = ""
                    } else {
                        volatile = text
                    }
                    onText(finals + volatile)
                }
            } catch {
                if self?.isCancelled == false { onFailure() }
            }
            return finals + volatile
        }

        let microphone = engine.inputNode
        let natural = microphone.outputFormat(forBus: 0)
        // A Mac with no microphone reports an empty format, and `installTap` would crash on it.
        guard natural.sampleRate > 0, natural.channelCount > 0,
              let converter = VoiceAudio.converter(from: natural, to: format)
        else { throw VoiceUnavailable(errorDescription: String(localized: "No microphone found")) }
        microphone.installTap(
            onBus: 0, bufferSize: 2048, format: natural,
            block: VoiceAudio.tap(converter: converter, format: format, input: input, onLevel: onLevel)
        )
        isTapped = true
        deviceObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { _ in
            MainActor.assumeIsolated { onFailure() }
        }
        engine.prepare()
        try engine.start()
    }

    func finish() async -> String {
        stopAudio()
        // Without ending the input first, finalizing never returns.
        input?.finish()
        do {
            try await analyzer?.finalizeAndFinishThroughEndOfInput()
        } catch {
            await analyzer?.cancelAndFinishNow()
        }
        return await results?.value ?? ""
    }

    func cancel() {
        isCancelled = true
        stopAudio()
        input?.finish()
        results?.cancel()
        if let analyzer { Task { await analyzer.cancelAndFinishNow() } }
    }

    private func stopAudio() {
        if let deviceObserver { NotificationCenter.default.removeObserver(deviceObserver) }
        deviceObserver = nil
        // `inputNode` is only touched when a tap is on it: reading it opens the microphone.
        guard isTapped else { return }
        isTapped = false
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
    }
}

/// The audio thread's side, kept off the main actor.
nonisolated enum VoiceAudio {
    @available(macOS 26, *)
    static func tap(
        converter: AVAudioConverter, format: AVAudioFormat,
        input: AsyncStream<AnalyzerInput>.Continuation, onLevel: @escaping @MainActor (Float) -> Void
    ) -> AVAudioNodeTapBlock {
        return { buffer, _ in
            if let converted = convert(buffer, with: converter, to: format) {
                input.yield(AnalyzerInput(buffer: converted))
            }
            let level = level(of: buffer)
            Task { @MainActor in onLevel(level) }
        }
    }

    static func converter(from natural: AVAudioFormat, to format: AVAudioFormat) -> AVAudioConverter? {
        let converter = AVAudioConverter(from: natural, to: format)
        converter?.primeMethod = .none
        // More than two channels would otherwise convert to silence.
        converter?.channelMap = [0]
        return converter
    }

    static func convert(_ buffer: AVAudioPCMBuffer, with converter: AVAudioConverter, to format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let ratio = format.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 16
        guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }
        nonisolated(unsafe) var next: AVAudioPCMBuffer? = buffer
        var error: NSError?
        converter.convert(to: output, error: &error) { _, status in
            status.pointee = next == nil ? .noDataNow : .haveData
            defer { next = nil }
            return next
        }
        return error == nil && output.frameLength > 0 ? output : nil
    }

    /// Loudness from 0 to 1, for the band's edge.
    static func level(of buffer: AVAudioPCMBuffer) -> Float {
        guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
        var sum: Float = 0
        for index in 0..<Int(buffer.frameLength) { sum += samples[index] * samples[index] }
        return min(1, (sum / Float(buffer.frameLength)).squareRoot() * 8)
    }
}
