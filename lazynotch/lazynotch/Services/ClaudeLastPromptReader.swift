import Foundation

/// Finds the last thing the user typed in a Claude transcript, so a session that appears mid-flight
/// (e.g. after lazyNotch relaunches) can be told apart before the next prompt.
nonisolated enum ClaudeLastPromptReader {
    static let tailBytes: UInt64 = 512 * 1024

    static func lastPrompt(transcriptPath: String) -> String? {
        tail(of: transcriptPath).flatMap(lastPrompt(inTranscriptTail:))
    }

    static func tail(of transcriptPath: String) -> String? {
        guard let handle = FileHandle(forReadingAtPath: transcriptPath) else { return nil }
        defer { try? handle.close() }
        guard let size = try? handle.seekToEnd() else { return nil }
        try? handle.seek(toOffset: size > tailBytes ? size - tailBytes : 0)
        guard let data = try? handle.readToEnd() else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    /// Typed prompts only: skips tool results, meta lines, interruptions and harness-injected text.
    static func lastPrompt(inTranscriptTail text: String) -> String? {
        for line in text.split(separator: "\n").reversed() {
            guard line.contains("\"user\""),
                  let json = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  let prompt = extractUserPrompt(from: json) else { continue }
            return prompt
        }
        return nil
    }

    static func extractUserPrompt(from json: [String: Any]) -> String? {
        guard json["type"] as? String == "user",
              json["isMeta"] as? Bool != true,
              json["isSidechain"] as? Bool != true,
              let message = json["message"] as? [String: Any] else {
            return nil
        }

        let rawPrompt: String?
        if let string = message["content"] as? String {
            rawPrompt = string
        } else if let parts = message["content"] as? [[String: Any]],
                  !parts.contains(where: { $0["type"] as? String == "tool_result" }) {
            rawPrompt = parts.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
                .joined(separator: " ")
        } else {
            rawPrompt = nil
        }

        guard let rawPrompt else { return nil }
        let stripped = SessionData.strippingPastedContentTags(SessionData.strippingT3StopNote(rawPrompt))
        let trimmed = stripped.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.hasPrefix("<"),
              !trimmed.hasPrefix("[Request interrupted"),
              !SessionData.isHarnessInjectedPrompt(trimmed) else {
            return nil
        }
        return trimmed
    }
}
