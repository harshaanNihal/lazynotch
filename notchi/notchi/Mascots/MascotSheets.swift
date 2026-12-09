import Foundation

/// Frame data for one image in `Mascots.xcassets`. A sheet is `frames` squares side by side.
struct MascotSheet: Equatable, Sendable {
    let frames: Int
    let width: Int
    let height: Int
    /// The opaque body's rows across every frame; the art below `bodyBottom` hangs under the baseline.
    let bodyTop: Int
    let bodyBottom: Int
    var bodyHeight: Int { bodyBottom - bodyTop }
}

enum MascotSheets {
    /// What each mascot plays for a mood.
    enum Task: String, Sendable { case working, waiting, idle, sleeping, compacting }

    static func assetName(forKey key: String) -> String { key.contains("_waiting_") ? key + "_amber" : key }

    static func sheet(forKey key: String) -> MascotSheet? { all[assetName(forKey: key)] }

    /// The sheet key for a task and emotion: the emotion's own, sob to sad and elated to happy, neutral, then the idle task.
    static func upstreamKey(
        family: String, task: Task, emotion: MascotEmotion.Kind,
        exists: (String) -> Bool = { sheet(forKey: $0) != nil }
    ) -> String? {
        let emotion = task == .sleeping || task == .compacting ? .neutral : emotion
        for t in [task, .idle] {
            for e in MascotEmotion.fallbacks(for: emotion) {
                let key = "\(family)_\(t.rawValue)_\(e.rawValue)"
                if exists(key) { return key }
            }
        }
        return nil
    }

    /// Frames per second, as the lab played them.
    static func fps(key: String, task: Task) -> Double {
        let emotion = key.split(separator: "_").dropFirst(2).first.map(String.init)
        if task == .compacting { return 6 }
        if task == .idle, emotion == "happy" || emotion == "elated" { return 7 }
        if key == "codex_working_happy" { return 7 }
        switch task {
        case .working: return 4
        case .waiting, .idle: return 3
        case .sleeping: return 2
        case .compacting: return 6
        }
    }

    /// Upstream's bob per task: period in seconds, amplitude in points at 22pt.
    static func bob(for task: Task) -> (period: Double, amplitude: Double) {
        switch task {
        case .working: (0.4, 0.5)
        case .waiting: (1.5, 0.5)
        case .idle: (1.5, 1.5)
        case .sleeping: (4, 0)
        case .compacting: (0.5, 0)
        }
    }

    static let all: [String: MascotSheet] = [
        "claude_compacting_neutral": .init(frames: 5, width: 64, height: 64, bodyTop: 25, bodyBottom: 64),
        "claude_idle_elated": .init(frames: 17, width: 64, height: 64, bodyTop: 23, bodyBottom: 64),
        "claude_idle_happy": .init(frames: 20, width: 64, height: 64, bodyTop: 24, bodyBottom: 64),
        "claude_idle_neutral": .init(frames: 6, width: 64, height: 64, bodyTop: 24, bodyBottom: 64),
        "claude_idle_sad": .init(frames: 6, width: 64, height: 64, bodyTop: 24, bodyBottom: 64),
        "claude_idle_sob": .init(frames: 6, width: 64, height: 64, bodyTop: 24, bodyBottom: 61),
        "claude_sleeping_neutral": .init(frames: 6, width: 64, height: 64, bodyTop: 9, bodyBottom: 64),
        "claude_waiting_happy_amber": .init(frames: 6, width: 64, height: 64, bodyTop: 1, bodyBottom: 64),
        "claude_waiting_neutral_amber": .init(frames: 6, width: 64, height: 64, bodyTop: 1, bodyBottom: 64),
        "claude_waiting_sad_amber": .init(frames: 6, width: 64, height: 64, bodyTop: 1, bodyBottom: 64),
        "claude_waiting_sob_amber": .init(frames: 6, width: 64, height: 64, bodyTop: 0, bodyBottom: 61),
        "claude_working_happy": .init(frames: 6, width: 64, height: 64, bodyTop: 1, bodyBottom: 64),
        "claude_working_neutral": .init(frames: 6, width: 64, height: 64, bodyTop: 1, bodyBottom: 64),
        "claude_working_sad": .init(frames: 6, width: 64, height: 64, bodyTop: 1, bodyBottom: 64),
        "claude_working_sob": .init(frames: 6, width: 64, height: 64, bodyTop: 1, bodyBottom: 61),
        "codex_compacting_neutral": .init(frames: 8, width: 64, height: 64, bodyTop: 17, bodyBottom: 64),
        "codex_idle_elated": .init(frames: 17, width: 64, height: 64, bodyTop: 16, bodyBottom: 64),
        "codex_idle_happy": .init(frames: 17, width: 64, height: 64, bodyTop: 16, bodyBottom: 64),
        "codex_idle_neutral": .init(frames: 6, width: 64, height: 64, bodyTop: 17, bodyBottom: 64),
        "codex_idle_sad": .init(frames: 7, width: 64, height: 64, bodyTop: 17, bodyBottom: 64),
        "codex_idle_sob": .init(frames: 6, width: 64, height: 64, bodyTop: 22, bodyBottom: 64),
        "codex_sleeping_neutral": .init(frames: 6, width: 64, height: 64, bodyTop: 9, bodyBottom: 64),
        "codex_waiting_happy_amber": .init(frames: 6, width: 64, height: 64, bodyTop: 12, bodyBottom: 64),
        "codex_waiting_neutral_amber": .init(frames: 6, width: 64, height: 64, bodyTop: 12, bodyBottom: 64),
        "codex_waiting_sad_amber": .init(frames: 7, width: 64, height: 64, bodyTop: 12, bodyBottom: 64),
        "codex_waiting_sob_amber": .init(frames: 6, width: 64, height: 64, bodyTop: 17, bodyBottom: 64),
        "codex_working_happy": .init(frames: 17, width: 64, height: 64, bodyTop: 2, bodyBottom: 64),
        "codex_working_neutral": .init(frames: 6, width: 64, height: 64, bodyTop: 2, bodyBottom: 64),
        "codex_working_sad": .init(frames: 7, width: 64, height: 64, bodyTop: 2, bodyBottom: 64),
        "codex_working_sob": .init(frames: 6, width: 64, height: 64, bodyTop: 2, bodyBottom: 64),
        "devin_compacting_neutral": .init(frames: 8, width: 64, height: 64, bodyTop: 17, bodyBottom: 64),
        "devin_idle_elated": .init(frames: 17, width: 64, height: 64, bodyTop: 14, bodyBottom: 64),
        "devin_idle_happy": .init(frames: 17, width: 64, height: 64, bodyTop: 14, bodyBottom: 64),
        "devin_idle_neutral": .init(frames: 7, width: 64, height: 64, bodyTop: 17, bodyBottom: 64),
        "devin_idle_sad": .init(frames: 7, width: 64, height: 64, bodyTop: 17, bodyBottom: 64),
        "devin_sleeping_neutral": .init(frames: 6, width: 64, height: 64, bodyTop: 13, bodyBottom: 64),
        "devin_waiting_neutral_amber": .init(frames: 6, width: 64, height: 64, bodyTop: 10, bodyBottom: 64),
        "devin_working_neutral": .init(frames: 4, width: 64, height: 64, bodyTop: 17, bodyBottom: 64),
        "ferris_gesture": .init(frames: 1, width: 1213, height: 732, bodyTop: 0, bodyBottom: 732),
        "ferris_happy": .init(frames: 1, width: 1218, height: 660, bodyTop: 0, bodyBottom: 660),
        "ferris_plain": .init(frames: 1, width: 1160, height: 779, bodyTop: 0, bodyBottom: 779),
        "g2_blink": .init(frames: 1, width: 12, height: 14, bodyTop: 1, bodyBottom: 14),
        "g2_idle": .init(frames: 2, width: 12, height: 14, bodyTop: 1, bodyBottom: 14),
        "g2_jump": .init(frames: 3, width: 12, height: 14, bodyTop: 0, bodyBottom: 13),
        "g2_run": .init(frames: 8, width: 12, height: 14, bodyTop: 0, bodyBottom: 14),
        "g_at-peace": .init(frames: 1, width: 32, height: 32, bodyTop: 1, bodyBottom: 31),
        "g_sleeping": .init(frames: 1, width: 32, height: 32, bodyTop: 1, bodyBottom: 31),
        "g_typing": .init(frames: 13, width: 32, height: 32, bodyTop: 1, bodyBottom: 32),
        "g_victorious": .init(frames: 1, width: 32, height: 32, bodyTop: 1, bodyBottom: 31),
    ]
}
