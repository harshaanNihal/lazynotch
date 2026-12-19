import SwiftUI

/// What a pack creature is told to draw. Colours arrive resolved: the renderer never chooses amber, fault or a band role.
struct ThemeCreatureContext {
    let mood: PetMood
    /// Draw inside size x size. Any value the app passes, fractional too, times the panel scale.
    let size: CGFloat
    /// The mood's colour here: alive, amber when it needs you, `inkDim` or `bandSlate` idle, `slateDeep` or `bandSlateDeep` asleep.
    let color: Color
    /// Marks on the body: `onAccent` in the panel, `bandOnAccent` on the band.
    let ink: Color
    /// The palette's avatar ring in the panel (nil for dark packs, the ink for light packs, `inkPrimary` under Increase Contrast); nil on the band.
    let outline: Color?
    /// Behind the creature: #000000 on the band, the ground in the panel.
    let surface: Color
    /// The agent's name, for creatures that show a letter.
    let label: String?
    /// Seconds; 0 whenever the host holds still (Reduce Motion, Still, paused, or glow off and not needs-you).
    let phase: Double
}

/// A pack's own creature, drawn in place of its avatar style on the closed notch, the flock strip, the cards and the panel.
/// The host adds the needs-you badge, the bob and the glow. Two creatures are the same when their ids match.
struct ThemeCreature: Equatable, Sendable {
    let id: String
    /// Customize: "Default (<label>)".
    let label: String
    let body: @MainActor @Sendable (ThemeCreatureContext) -> AnyView

    init<V: View>(id: String, label: String, @ViewBuilder body: @escaping @MainActor @Sendable (ThemeCreatureContext) -> V) {
        self.id = id
        self.label = label
        self.body = { AnyView(body($0)) }
    }

    nonisolated static func == (a: ThemeCreature, b: ThemeCreature) -> Bool { a.id == b.id }
}
