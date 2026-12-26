import Foundation

struct CursorIntegration: ProviderIntegration {
    nonisolated let provider: AgentProvider = .cursor
    nonisolated private let directoryURL: URL
    nonisolated init() { self.init(directoryURL: CursorHookInstaller.cursorDirectoryURL) }
    nonisolated init(directoryURL: URL) { self.directoryURL = directoryURL }

    nonisolated var displayName: String { "Cursor" }
    nonisolated var spinnerVerb: String { "Cursoring" }
    nonisolated var transcriptFormat: TranscriptFormat? { nil }
    nonisolated var capabilities: ProviderCapabilities {
        ProviderCapabilities(
            connectsOnRequest: true
        )
    }

    nonisolated private static let lazyNotchToolNamesByCursorToolName = [
        "Shell": "Bash",
    ]

    @discardableResult
    nonisolated func installIfNeeded() -> Bool {
        CursorHookInstaller.installIfNeeded(in: directoryURL)
    }

    nonisolated func uninstall() {
        CursorHookInstaller.uninstall(in: directoryURL)
    }

    nonisolated func isProviderAvailable() -> Bool {
        FileManager.default.fileExists(atPath: directoryURL.path)
    }

    nonisolated var hookScriptURL: URL? { CursorHookInstaller.scriptURL(in: directoryURL) }

    nonisolated func isInstalled() -> Bool {
        CursorHookInstaller.isInstalled(in: directoryURL)
    }

    nonisolated func configureForLaunch() {}

    nonisolated func normalize(_ envelope: AgentHookEnvelope) -> AgentObservation? {
        guard let event = NormalizedAgentEvent.cursorEvent(named: envelope.event) else {
            return nil
        }

        let prompt = PromptRecord(UserPromptContentParser.parse(
            envelope.userPrompt,
            reportedHasAttachments: envelope.hasAttachments == true
        ))

        let observation = AgentObservation.fromHook(
            envelope,
            event: event,
            context: ObservedContext(cwd: envelope.cwd),
            tool: envelope.tool.map { Self.lazyNotchToolNamesByCursorToolName[$0] ?? $0 },
            prompt: prompt
        )
        // The hook's name for a `stop` whose status is an error.
        guard envelope.event == "stopFailure" else { return observation }
        return AgentObservation(
            sessionKey: observation.sessionKey,
            context: observation.context,
            kind: .turnEnded(reply: nil, failed: true)
        )
    }
}
