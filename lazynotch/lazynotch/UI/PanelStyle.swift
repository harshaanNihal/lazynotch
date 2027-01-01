import SwiftUI

enum NotchConstants {
    static let expandedPanelSize = CGSize(width: 450, height: 450)
    static let expandedPanelHorizontalPadding: CGFloat = 19 * 2
    static let expandedPanelContentInset: CGFloat = 48
    static let expandedPanelHitTestSlack: CGFloat = 48
    static let expandedPanelVerticalInset: CGFloat = 24

    static var expandedPanelContentWidth: CGFloat {
        expandedPanelSize.width - expandedPanelContentInset
    }

    static func sideWidth(notchHeight: CGFloat) -> CGFloat {
        max(0, notchHeight - 12) + 24
    }

    /// The closed notch's corner radii: top corners meet the menu bar, bottom ones round the black band.
    static let closedCornerRadii = (top: CGFloat(6), bottom: CGFloat(14))
    /// The open panel's and the island's corner radii.
    static let openedCornerRadii = (top: CGFloat(19), bottom: CGFloat(24))

    /// An ear icon's offset from the notch's centre: a quarter of the ear plus the closed shape's top radius.
    static func earIconOffset(sideWidth: CGFloat) -> CGFloat {
        sideWidth / 4 + closedCornerRadii.top
    }

    static func expandedContentHeight(notchHeight: CGFloat, box: PanelBox = .standard) -> CGFloat {
        box.height - notchHeight
    }

    static func panelSize(scale: CGFloat, box: PanelBox = .standard) -> CGSize {
        CGSize(
            width: box.width * scale + expandedPanelHorizontalPadding + expandedPanelHitTestSlack,
            height: box.height * scale + expandedPanelVerticalInset
        )
    }
}

enum PanelTypography {
    static let enlargedFontScale: CGFloat = 1.125

    static func fontScale(panelScale: CGFloat) -> CGFloat {
        panelScale > 1 ? enlargedFontScale : 1
    }

    @MainActor
    static func font(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design? = nil,
        tabular: Bool = false
    ) -> Font {
        let font = ThemeStore.shared.resolved.typography.font(size: size, weight: weight, design: design, tabular: tabular)
        return tabular ? font.monospacedDigit() : font
    }
}

/// Text whose numerals take the pack's data face and whose words keep the pack's own face
/// (Neo Mirai: Azeret Mono figures inside Chakra Petch sentences). Other packs render it as one tabular run.
struct PanelDataText: View {
    let text: String
    var size: CGFloat
    var weight: Font.Weight = .regular
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let typography = ThemeStore.shared.resolved.typography
        let scaled = size * PanelTypography.fontScale(panelScale: panelScale)
        var attributed = AttributedString()
        for run in typography.textRuns(text) {
            var piece = AttributedString(run.text)
            piece.font = PanelTypography.font(size: scaled, weight: weight, tabular: run.isData || typography.dataFamily == nil)
            attributed += piece
        }
        return Text(attributed)
    }
}

/// Shared panel measurements. Pages use these so their content lines up with the tab labels.
enum PanelMetrics {
    /// Where page content and the page tab labels start from the panel's side edge, before scaling.
    static let contentInset: CGFloat = 22

    static func contentInset(panelScale: CGFloat) -> CGFloat { contentInset * panelScale }
}

private struct PanelScaleKey: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    var panelScale: CGFloat {
        get { self[PanelScaleKey.self] }
        set { self[PanelScaleKey.self] = newValue }
    }
}

extension View {
    /// Pads the given edges with the shared content inset, scaled by the panel scale.
    func panelContentInset(_ edges: Edge.Set = .horizontal) -> some View {
        modifier(PanelContentInsetModifier(edges: edges))
    }

    func panelIcon(size: CGFloat, weight: Font.Weight = .regular) -> some View {
        modifier(PanelIconModifier(size: size, weight: weight))
    }

    func panelFont(
        size: CGFloat,
        weight: Font.Weight = .regular,
        design: Font.Design? = nil,
        tabular: Bool = false,
        transform: @escaping (Font) -> Font = { $0 }
    ) -> some View {
        modifier(PanelFontModifier(size: size, weight: weight, design: design, tabular: tabular, transform: transform))
    }

    /// On a scroll view: a short fade at the top and a longer one at the bottom, each only while content runs past that
    /// edge, so a scrolled page dissolves instead of being sliced flat and a page at rest keeps its first row crisp.
    /// `bottomClearance` is blank space the content keeps under its last row so the fade never dissolves it; it doesn't
    /// count as content below, so a page whose last row already shows in full at rest gets no bottom fade.
    func panelScrollFade(scale: CGFloat, bottomClearance: CGFloat = 0) -> some View {
        modifier(PanelScrollFade(scale: scale, bottomClearance: bottomClearance))
    }

    /// Grows the click area by `h`/`v` on each side without shifting layout.
    func widenHitArea(h: CGFloat = 0, v: CGFloat = 0) -> some View {
        padding(.horizontal, h).padding(.vertical, v).contentShape(Rectangle())
            .padding(.horizontal, -h).padding(.vertical, -v)
    }
}

struct PanelContentInsetModifier: ViewModifier {
    @Environment(\.panelScale) private var panelScale
    let edges: Edge.Set

    func body(content: Content) -> some View {
        content.padding(edges, PanelMetrics.contentInset(panelScale: panelScale))
    }
}

struct PanelIconModifier: ViewModifier {
    @Environment(\.panelScale) private var panelScale
    let size: CGFloat
    let weight: Font.Weight

    func body(content: Content) -> some View {
        content.font(.system(size: size * panelScale, weight: weight))
    }
}

struct PanelFontModifier: ViewModifier {
    @Environment(\.panelScale) private var panelScale
    let size: CGFloat
    let weight: Font.Weight
    let design: Font.Design?
    let tabular: Bool
    let transform: (Font) -> Font

    func body(content: Content) -> some View {
        let scaledSize = size * PanelTypography.fontScale(panelScale: panelScale)
        return content.font(transform(PanelTypography.font(size: scaledSize, weight: weight, design: design, tabular: tabular)))
    }
}

extension Notification.Name {
    static let lazyNotchShouldCollapse = Notification.Name("lazyNotchShouldCollapse")
    static let lazyNotchOpenAsk = Notification.Name("lazyNotchOpenAsk")
    static let notchDeckOpenPage = Notification.Name("notchDeckOpenPage")
    static let notchDeckOpenSession = Notification.Name("notchDeckOpenSession")
    static let lazyNotchQuestionOptionShortcut = Notification.Name("lazyNotchQuestionOptionShortcut")
}

private struct PanelScrollFade: ViewModifier {
    let scale: CGFloat
    let bottomClearance: CGFloat
    @State private var edges = ScrollFadeEdges()

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: ScrollFadeEdges.self) { ScrollFadeEdges($0, bottomClearance: bottomClearance) } action: { _, new in edges = new }
            .mask(
                VStack(spacing: 0) {
                    LinearGradient(colors: [edges.top ? .clear : .black, .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 10 * scale)
                    Color.black
                    LinearGradient(colors: [.black, edges.bottom ? .clear : .black], startPoint: .top, endPoint: .bottom)
                        .frame(height: 16 * scale)
                }
            )
    }
}

/// Which edges of a scroll view have content beyond them.
struct ScrollFadeEdges: Equatable {
    var top = false
    var bottom = false

    init() {}

    init(_ geo: ScrollGeometry, bottomClearance: CGFloat = 0) {
        top = geo.contentOffset.y + geo.contentInsets.top > 1
        bottom = geo.contentOffset.y + geo.containerSize.height < geo.contentSize.height + geo.contentInsets.bottom - bottomClearance - 1
    }
}

extension View {
    /// A card's one headline: 18 pt semibold, in the theme's headline face.
    func cardHeadline() -> some View {
        panelFont(size: 18, weight: .semibold, design: ThemeStore.shared.resolved.typography.headlineFollowsPack ? nil : .serif) { $0.monospacedDigit() }
            .foregroundColor(ThemeStore.shared.resolved.palette.inkPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    /// A field sunk into a card: the card's own fill is the well, so the field takes the ground, edged for outline cards.
    func cardSink(radius: CGFloat) -> some View {
        let theme = ThemeStore.shared.resolved
        let shape = RoundedRectangle(cornerRadius: theme.corners.radius(radius), style: .continuous)
        return background(shape.fill(theme.palette.ground))
            .overlay(shape.strokeBorder(theme.palette.inkPrimary.opacity(0.08), lineWidth: 1).allowsHitTesting(false))
    }
}

/// A filled row or box standing out from a card.
@MainActor var cardLift: Color { ThemeStore.shared.resolved.palette.inkPrimary.opacity(CardMaterial.lift) }

extension Text {
    /// "2 hr ago", and "now" for the first minute, where the system's own words are "in 0 sec".
    static func age(_ date: Date) -> Text {
        date.timeIntervalSinceNow > -60 ? Text("now") : Text(date, format: .relative(presentation: .numeric, unitsStyle: .narrow))
    }
}
