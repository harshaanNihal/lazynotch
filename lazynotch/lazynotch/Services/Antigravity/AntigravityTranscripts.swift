import Foundation
import os

/// Token counts from Antigravity's own transcripts (`brain/<chat>/…/transcript.jsonl`). They cover every run,
/// including `agy -p` in the background, which draws no statusline and so never reaches the relay.
/// Only the model, the time and the counts are kept; the text in them never is.
nonisolated final class AntigravityTranscripts: Sendable {
    struct Reply: Equatable, Sendable {
        let time: Date
        let model: String
        /// Without what came from the cache, unlike the statusline's running total.
        let input: Int
        let cacheRead: Int
        let output: Int
    }

    private struct Stamp: Equatable, Sendable {
        let size: Int
        let modified: Date
    }

    static let shared = AntigravityTranscripts(brain: AntigravityStatusline().configDirectory.appendingPathComponent("brain", isDirectory: true))

    private let brain: URL
    /// Tens of megabytes in all, and only the chats that grew are read again.
    private let cache = OSAllocatedUnfairLock<[String: (stamp: Stamp, replies: [Reply])]>(initialState: [:])

    init(brain: URL) { self.brain = brain }

    /// Replies by chat id. The id is the relay's session id too.
    func replies() -> [String: [Reply]] {
        let known = cache.withLock { $0 }
        var next: [String: (stamp: Stamp, replies: [Reply])] = [:]
        for chat in (try? FileManager.default.contentsOfDirectory(atPath: brain.path)) ?? [] {
            let url = brain.appendingPathComponent("\(chat)/.system_generated/logs/transcript.jsonl")
            guard let facts = try? FileManager.default.attributesOfItem(atPath: url.path),
                  let size = facts[.size] as? Int, let modified = facts[.modificationDate] as? Date else { continue }
            let stamp = Stamp(size: size, modified: modified)
            if let hit = known[chat], hit.stamp == stamp {
                next[chat] = hit
            } else {
                autoreleasepool {
                    guard let data = try? Data(contentsOf: url) else { return }
                    next[chat] = (stamp, Self.parse(data))
                }
            }
        }
        let latest = next
        cache.withLock { $0 = latest }
        return latest.mapValues(\.replies).filter { !$0.value.isEmpty }
    }

    static func parse(_ data: Data) -> [Reply] {
        let mark = Data("\"output_tokens\"".utf8)
        var lastModel: String?
        return data.split(separator: UInt8(ascii: "\n")).compactMap { line in
            // Most lines are long tool results without counts: skipped before they are decoded.
            guard line.range(of: mark) != nil,
                  let object = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any],
                  let stamp = object["created_at"] as? String,
                  let time = (try? Date(stamp, strategy: .iso8601)) ?? (try? Date(stamp, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
            else { return nil }
            func count(_ key: String) -> Int { max(0, (object[key] as? NSNumber)?.intValue ?? 0) }
            let model = (object["model"] as? String).flatMap { $0.isEmpty ? nil : name($0) } ?? lastModel ?? "Gemini"
            lastModel = model
            let reply = Reply(time: time, model: model, input: count("input_tokens"), cacheRead: count("cache_read_tokens"), output: count("output_tokens"))
            return reply.input + reply.cacheRead + reply.output > 0 ? reply : nil
        }
    }

    /// "gemini-4-hydrogen-tiered-high" as the statusline writes it: "Gemini 4 Hydrogen (High)".
    static func name(_ id: String) -> String {
        var words = id.split(separator: "-").map(String.init)
        guard words.count > 1 else { return id }
        let efforts = ["minimal": "Minimal", "low": "Low", "medium": "Medium", "high": "High", "xhigh": "Extra High"]
        let effort = words.last.flatMap { efforts[$0] }
        if effort != nil { words.removeLast() }
        if words.last == "tiered" { words.removeLast() }
        let name = words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
        return effort.map { "\(name) (\($0))" } ?? name
    }

    static func buckets(from chats: [String: [Reply]], calendar: Calendar) -> DayModelBuckets {
        var buckets: DayModelBuckets = [:]
        for reply in chats.values.joined() {
            let day = DailyCostReport.dayKey(reply.time, calendar: calendar)
            buckets[day, default: [:]][reply.model, default: ModelTokenTotals()] += ModelTokenTotals(
                input: reply.input, cacheRead: reply.cacheRead, output: reply.output,
                costNanos: AntigravitySamples.apiEquivalentNanos(model: reply.model, input: reply.input, output: reply.output, cacheRead: reply.cacheRead),
                requestCount: 1, pricedCount: 1)
        }
        return buckets
    }
}
