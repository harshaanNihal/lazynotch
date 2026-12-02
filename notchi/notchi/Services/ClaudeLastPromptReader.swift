import Foundation

/// Finds the last thing the user typed in a Claude transcript, so a session that appears mid-flight
/// (e.g. after NotchDeck relaunches) can be told apart before the next prompt.
nonisolated enum ClaudeLastPromptReader {
    static let tailBytes: UInt64 = 512 * 1024

    static func lastPrompt(transcriptPath: String) -> String? {
        guard let handle = FileHandle(forReadingAtPath: transcriptPath) else { return nil }
        defer { try? handle.close() }
        guard let size = try? handle.seekToEnd() else { return nil }
        try? handle.seek(toOffset: size > tailBytes ? size - tailBytes : 0)
        guard let data = try? handle.readToEnd() else { return nil }
        return lastPrompt(inTranscriptTail: String(decoding: data, as: UTF8.self))
    }

    /// Typed prompts only: skips tool results, meta lines and harness-injected text.
    static func lastPrompt(inTranscriptTail text: String) -> String? {
        for line in text.split(separator: "\n").reversed() {
            guard line.contains("\"user\""),
                  let json = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  json["type"] as? String == "user",
                  json["isMeta"] as? Bool != true,
                  let message = json["message"] as? [String: Any] else { continue }
            let prompt: String?
            if let string = message["content"] as? String {
                prompt = string
            } else if let parts = message["content"] as? [[String: Any]],
                      !parts.contains(where: { $0["type"] as? String == "tool_result" }) {
                prompt = parts.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
                    .joined(separator: " ")
            } else {
                prompt = nil
            }
            guard let trimmed = prompt?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty,
                  !trimmed.hasPrefix("<"),
                  !SessionData.isHarnessInjectedPrompt(trimmed) else { continue }
            return trimmed
        }
        return nil
    }
}
