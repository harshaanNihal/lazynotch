import Foundation

/// `lazynotch notify` and `lazynotch ask` in a terminal or a script. Both talk to the running app, and only while Agent tools is on.
nonisolated enum ScriptCommand {
    static let help = """
        Usage: lazynotch notify "<title>" [--detail <text>] [--url <link>] [--alert]
               lazynotch ask "<question>" [--yes <label>] [--no <label>] [--wait <seconds>]

          notify   show a note in the notch
          ask      ask yes or no there, and wait. Prints yes or no.
                   Ends with 0 for yes, 1 for no, and 2 when there was no answer:
                   lazynotch ask "Ship it?" && ./deploy.sh
        """

    struct Problem: LocalizedError {
        let errorDescription: String?
        init(_ text: String) { errorDescription = text }
    }

    /// 2 is "no answer", so a script never takes a failure for a no, or for a yes.
    static let noAnswer: Int32 = 2

    typealias Send = (_ tool: String, _ arguments: [String: Any]) throws -> [String: Any]

    static func run(_ command: String, _ words: [String]) -> Int32 {
        do {
            return try run(command, words, send: send, sleep: { Thread.sleep(forTimeInterval: $0) }, output: { print($0) })
        } catch {
            FileHandle.standardError.write(Data("lazynotch: \(error.localizedDescription)\n".utf8))
            return noAnswer
        }
    }

    static func run(_ command: String, _ words: [String], send: Send, sleep: (TimeInterval) -> Void, output: (String) -> Void) throws -> Int32 {
        if words.isEmpty || words == ["--help"] { output(help); return words.isEmpty ? noAnswer : 0 }
        if command == "notify" {
            let (title, options) = try parse(words, values: ["detail", "url"], switches: ["alert"])
            var arguments: [String: Any] = ["title": title, "level": options["alert"] == nil ? "info" : "alert"]
            arguments["detail"] = options["detail"]
            if let url = options["url"] {
                guard let scheme = URL(string: url)?.scheme?.lowercased(), ["http", "https"].contains(scheme) else { throw Problem("--url takes an http or https link.") }
                arguments["url"] = url
            }
            _ = try send("notify", arguments)
            return 0
        }
        let (question, options) = try parse(words, values: ["yes", "no", "wait"], switches: [])
        var limit = TimeInterval.infinity
        if let wait = options["wait"] {
            guard let seconds = TimeInterval(wait), seconds > 0 else { throw Problem("--wait takes a number of seconds.") }
            limit = seconds
        }
        var arguments: [String: Any] = ["question": question]
        arguments["yes"] = options["yes"]
        arguments["no"] = options["no"]
        guard let id = try send("ask", arguments)["id"] as? String else { throw Problem("lazyNotch didn't take the question.") }
        var waited: TimeInterval = 0
        while waited < limit {
            sleep(1)
            waited += 1
            switch try send("ask_answer", ["id": id])["answer"] as? String {
            case "yes": output("yes"); return 0
            case "no": output("no"); return 1
            case nil: continue
            default: throw Problem("The question was closed without an answer.")
            }
        }
        // Takes the question away at once instead of leaving it there for a script that has moved on.
        _ = try? send("ask_answer", ["id": id, "close": true])
        throw Problem("No answer in \(Int(limit)) seconds.")
    }

    /// One text, then options. Two loose words are almost always a forgotten pair of quotes.
    static func parse(_ words: [String], values: Set<String>, switches: Set<String>) throws -> (text: String, options: [String: String]) {
        var texts: [String] = [], options: [String: String] = [:]
        var rest = words[...]
        while let word = rest.popFirst() {
            guard word.hasPrefix("--"), word.count > 2 else { texts.append(word); continue }
            let name = String(word.dropFirst(2))
            if switches.contains(name) {
                options[name] = ""
            } else if values.contains(name) {
                guard let value = rest.popFirst() else { throw Problem("\(word) needs a value.") }
                options[name] = value
            } else {
                throw Problem("I don't know \(word).\n\(help)")
            }
        }
        guard texts.count == 1, !texts[0].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw Problem(texts.count > 1 ? "Put the text in quotes." : "Say something, in quotes.")
        }
        return (texts[0], options)
    }

    private static func send(_ tool: String, _ arguments: [String: Any]) throws -> [String: Any] {
        guard let data = MCPBridge.forwardOverSocket(MCPBridge.ToolCall(tool: tool, arguments: arguments)),
              let reply = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw Problem("lazyNotch isn't running, or didn't answer.")
        }
        if let error = reply["error"] as? String { throw Problem(error) }
        return reply
    }
}
