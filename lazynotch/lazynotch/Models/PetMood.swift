import SwiftUI

enum PetMood: Equatable {
    case needsYou, working, idle, asleep

    /// A session can be processing while its task still reads idle (between tool calls).
    init(task: LazyNotchTask, isProcessing: Bool = false) {
        if isProcessing, task == .idle || task == .sleeping {
            self = .working
            return
        }
        switch task {
        case .waiting: self = .needsYou
        case .working, .compacting: self = .working
        case .sleeping: self = .asleep
        case .idle: self = .idle
        }
    }

    var color: Color { color(in: ThemeStore.shared.resolved.palette) }

    func color(in palette: ThemePalette) -> Color {
        switch self {
        case .needsYou: palette.needsYouFill
        case .working: palette.aliveFill
        case .idle: palette.inkDim
        case .asleep: palette.slateDeep
        }
    }

    var inkColor: Color {
        let palette = ThemeStore.shared.resolved.palette
        switch self {
        case .needsYou: return palette.needsYouInk
        case .working: return palette.aliveInk
        case .idle: return palette.inkDim
        case .asleep: return palette.slateDeep
        }
    }

    func bandColor(in palette: ThemePalette) -> Color {
        switch self {
        case .needsYou: palette.bandNeedsYou
        case .working: palette.bandAlive
        case .idle: palette.bandSlate
        case .asleep: palette.bandSlateDeep
        }
    }

    var label: String {
        switch self {
        case .needsYou: String(localized: "needs you")
        case .working: String(localized: "busy")
        case .idle: String(localized: "resting")
        case .asleep: String(localized: "asleep")
        }
    }
}
