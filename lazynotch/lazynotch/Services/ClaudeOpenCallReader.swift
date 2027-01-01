import Foundation

/// Finds the tool call a Claude session is still waiting on, from the end of its session file.
nonisolated enum ClaudeOpenCallReader {
    struct Call {
        let id: String
        let name: String
        let input: [String: Any]
    }

    static func openCall(transcriptPath: String) -> Call? {
        ClaudeLastPromptReader.tail(of: transcriptPath).flatMap(openCall(inTranscriptTail:))
    }

    /// A question comes first. Of several other open calls nothing says which one asks, so none is shown.
    static func openCall(inTranscriptTail text: String) -> Call? {
        var answered: Set<String> = []
        var open: [Call] = []
        for line in text.split(separator: "\n").reversed() {
            guard let json = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  json["isSidechain"] as? Bool != true,
                  let type = json["type"] as? String, type == "user" || type == "assistant" else { continue }
            let parts = (json["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
            if type == "user" {
                let results = parts.compactMap { $0["tool_use_id"] as? String }
                // Anything typed after a call means that the call is over.
                if results.isEmpty, json["isMeta"] as? Bool != true { break }
                answered.formUnion(results)
            } else {
                open += parts.compactMap { part in
                    guard part["type"] as? String == "tool_use",
                          let id = part["id"] as? String, !answered.contains(id),
                          let name = part["name"] as? String else { return nil }
                    return Call(id: id, name: name, input: part["input"] as? [String: Any] ?? [:])
                }
            }
        }
        return open.first { $0.name == "AskUserQuestion" } ?? (open.count == 1 ? open.first : nil)
    }
}
