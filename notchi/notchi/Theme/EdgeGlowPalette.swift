import SwiftUI

/// The Edge Glow presets' raw colours live here with the other palettes.
extension EdgeGlowPreset {
    /// The finish colours in order along the edge; nil takes the theme's alive colour.
    var finish: [Color]? {
        switch self {
        case .mood: nil
        case .firefly: Self.hex(0xE9F7A1, 0xD6F57C)
        case .spectrum: AccentChoice.allCases.map(\.fill)
        // The community Apple Intelligence set with its orange #FFBA71 swapped for cyan, so amber stays needs-you's.
        case .intelligence: Self.hex(0x8D9FFF, 0x5CD6FF, 0xBC82F3, 0xF5B9EA, 0xFF6778, 0xC686FF)
        case .aurora: Self.hex(0x4ADE80, 0x2DD4BF, 0x22D3EE, 0xA78BFA)
        case .ocean: Self.hex(0x2563EB, 0x06B6D4, 0x5EEAD4)
        case .glacier: Self.hex(0xA5DCFF, 0x8FE6F5, 0xF2FAFF)
        case .orchid: Self.hex(0xD8B8FF, 0xF5B0EC, 0xFF8FC8)
        case .mono: Self.hex(0xF4F4F6)
        case .nightSky: Self.hex(0x4F46E5, 0x6D5BF5, 0x8B5CF6, 0x3730A3)
        }
    }

    /// The crisp core line's colour on a finish; nil draws a whitened tint of the finish colours.
    var core: Color? {
        switch self {
        case .firefly: Self.hex(0xFFFFF2)[0]
        case .mono: Self.hex(0xFFFFFF)[0]
        default: nil
        }
    }

    private static func hex(_ values: UInt32...) -> [Color] {
        values.map { Color(red: Double($0 >> 16 & 0xFF) / 255, green: Double($0 >> 8 & 0xFF) / 255, blue: Double($0 & 0xFF) / 255) }
    }
}
