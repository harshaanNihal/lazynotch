import SwiftUI

/// What a page's cards are made of. A theme brings one, and Theme › Mix your own can swap it.
nonisolated enum CardMaterial: String, Codable, CaseIterable, Equatable, Sendable {
    case soft, outline, line, rule, block, screen, glass, stitched, cut, sticker, split

    var label: String {
        switch self {
        case .soft: String(localized: "Soft", comment: "A card material: a plain filled card.")
        case .outline: String(localized: "Outlined", comment: "A card material: filled, with a thin outline.")
        case .line: String(localized: "Line", comment: "A card material: only an outline.")
        case .rule: String(localized: "Ruled", comment: "A card material: only a line above.")
        case .block: String(localized: "Block", comment: "A card material: a hard outline and a hard shadow.")
        case .screen: String(localized: "Screen", comment: "A card material: a glowing old monitor.")
        case .glass: String(localized: "Glass", comment: "A card material.")
        case .stitched: String(localized: "Stitched", comment: "A card material: cloth with a stitched edge.")
        case .cut: String(localized: "Cut", comment: "A card material: two corners cut off.")
        case .sticker: String(localized: "Sticker", comment: "A card material: a white border and a soft shadow.")
        case .split: String(localized: "Split", comment: "A card material: two halves, like a split-flap board.")
        }
    }

    /// Rules run the column's full width, so their content starts at its edge.
    func inset(_ base: CGFloat) -> CGFloat { self == .rule ? 0 : base }

    /// Room the drawing takes outside the card, so two never touch.
    var gap: CGFloat { self == .sticker ? 16 : 12 }

    /// Every opaque colour text can sit on, for the contrast tests.
    @MainActor
    func grounds(_ p: ThemePalette, isLight: Bool) -> [Color] {
        switch self {
        case .line, .rule: [p.ground]
        case .screen: [ThemePalette.mix(p.ground, p.well, Self.screenFill), ThemePalette.mix(ThemePalette.mix(p.ground, p.well, Self.screenFill), p.aliveInk, 0.05)]
        case .glass:
            isLight
                ? [ThemePalette.mix(p.ground, .white, 0.72), ThemePalette.mix(p.ground, .white, 0.34)]
                : [ThemePalette.mix(p.ground, p.inkPrimary, 0.11), ThemePalette.mix(p.ground, p.inkPrimary, 0.04)]
        case .split: [p.well, ThemePalette.mix(p.well, .white, Self.flapLift)]
        default: [p.well]
        }
    }

    /// `palette` with its small-text inks strong enough for these cards, lit from below or not, and for the raised rows on them.
    @MainActor
    func legible(_ palette: ThemePalette, isLight: Bool) -> ThemePalette {
        let plain = grounds(palette, isLight: isLight)
        let raised = plain.map { ThemePalette.mix($0, palette.inkPrimary, Self.lift) }
        let lit = raised + [palette.needsYouFill, palette.aliveFill, palette.fault].flatMap { light in
            plain.map { ThemePalette.mix($0, light, CardSurface.glowOpacity) }
        }
        func strong(_ ink: Color) -> Color {
            guard (plain + lit).contains(where: { ThemePalette.contrastRatio(ink, $0) < 4.5 }) else { return ink }
            return isLight
                ? ThemePalette.darkened(ink, againstAll: plain + lit, targetContrast: 4.55)
                : ThemePalette.lightened(ink, againstAll: plain + lit, targetContrast: 4.55)
        }
        var p = palette
        p.inkSecondary = strong(p.inkSecondary)
        p.inkDimText = strong(p.inkDimText)
        p.aliveInk = strong(p.aliveInk)
        p.needsYouInk = strong(p.needsYouInk)
        p.fault = strong(p.fault)
        // A bubble in the card's own colour would leave the user's message floating.
        if p.promptBubbleFill == p.well { p.promptBubbleFill = ThemePalette.mix(p.well, p.inkPrimary, 0.12) }
        return p
    }

    static let screenFill = 0.6
    /// How much ink a raised row on a card is mixed with (`cardLift`).
    static let lift = 0.07
    static let flapLift = 0.03
}

/// A card's surface, drawn from the theme it is given.
struct CardSurface: View {
    let theme: ResolvedTheme
    let radius: CGFloat
    /// A quiet light from the bottom edge in the moment's colour; nil for none.
    var glow: Color? = nil

    /// Low enough that every ink on the card keeps its contrast (`CardLayoutTests`).
    nonisolated static let glowOpacity = 0.08

    private var isLight: Bool { theme.colorScheme == .light }

    var body: some View {
        let p = theme.palette
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        ZStack {
            switch theme.material {
            case .soft:
                shape.fill(p.well)
            case .outline:
                shape.fill(p.well)
                shape.strokeBorder(p.inkPrimary.opacity(0.1), lineWidth: 1)
            case .line:
                shape.strokeBorder(p.inkPrimary.opacity(0.18), lineWidth: 1)
            case .rule:
                Rectangle().fill(p.inkPrimary).frame(height: 2).frame(maxHeight: .infinity, alignment: .top)
            case .block:
                shape.fill(ThemePalette.mix(p.ground, p.aliveInk, 0.42)).offset(x: 3, y: 3)
                shape.fill(p.well)
                shape.strokeBorder(p.aliveInk.opacity(0.62), lineWidth: 1.5)
            case .screen:
                shape.fill(p.well.opacity(CardMaterial.screenFill))
                // Stacked rings fall off like a blur, at none of its cost.
                ForEach([22, 17, 12.5, 8.5, 5, 2.5] as [CGFloat], id: \.self) { shape.strokeBorder(p.aliveInk.opacity(0.018), lineWidth: $0) }
                shape.strokeBorder(p.aliveInk.opacity(0.42), lineWidth: 1)
            case .glass:
                let sheen = isLight ? [Color.white.opacity(0.72), .white.opacity(0.34)] : [p.inkPrimary.opacity(0.11), p.inkPrimary.opacity(0.04)]
                shape.fill(LinearGradient(colors: sheen, startPoint: .topLeading, endPoint: .bottom))
                shape.strokeBorder(
                    LinearGradient(
                        colors: isLight ? [.white, .white.opacity(0.7)] : [p.inkPrimary.opacity(0.34), p.inkPrimary.opacity(0.09)],
                        startPoint: .top, endPoint: .center
                    ), lineWidth: 1
                )
            case .stitched:
                shape.fill(p.well).shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
                RoundedRectangle(cornerRadius: max(0, radius - 4), style: .continuous)
                    .inset(by: 4)
                    .strokeBorder(p.inkSecondary.opacity(0.32), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
            case .cut:
                CutCorners(cut: 16).fill(p.well)
            case .sticker:
                shape.fill(Color.white).padding(-3).shadow(color: .black.opacity(0.22), radius: 4, y: 2)
                shape.fill(p.well)
            case .split:
                shape.fill(p.well)
                shape.fill(LinearGradient(stops: [
                    .init(color: .white.opacity(CardMaterial.flapLift), location: 0), .init(color: .white.opacity(CardMaterial.flapLift), location: 0.5),
                    .init(color: .clear, location: 0.5),
                ], startPoint: .top, endPoint: .bottom))
                shape.strokeBorder(Color.black.opacity(0.35), lineWidth: 1)
            }
            if let glow, theme.glow != .off {
                let outline = theme.material == .cut ? AnyShape(CutCorners(cut: 16)) : AnyShape(shape)
                outline.fill(LinearGradient(colors: [glow.opacity(Self.glowOpacity), glow.opacity(0)], startPoint: .bottom, endPoint: .center))
            }
        }
    }
}

/// A rectangle with its top right and bottom left corners cut.
private struct CutCorners: Shape {
    let cut: CGFloat

    func path(in r: CGRect) -> Path {
        let c = min(cut, r.width / 3, r.height / 3)
        return Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY + c))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY - c))
            p.closeSubpath()
        }
    }
}
