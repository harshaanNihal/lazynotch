import SwiftUI

struct QuestionOptionStyle {
    let rowFill: Color
    let badgeFill: Color
    let stroke: Color
    let strokeWidth: CGFloat
    let shadowColor: Color
    let shadowRadius: CGFloat
    let shadowYOffset: CGFloat

    init(isHovered: Bool, isSelected: Bool, isPressed: Bool, accent: Color, deepAccent: Color) {
        let badgeOpacity: Double
        let strokeOpacity: Double
        let shadowOpacity: Double
        if isPressed {
            badgeOpacity = 1
            strokeOpacity = 0.7
            strokeWidth = 1.25
            shadowOpacity = 0.08
            shadowRadius = 3
            shadowYOffset = 1
        } else if isHovered {
            badgeOpacity = 1
            strokeOpacity = isSelected ? 0.58 : 0.46
            strokeWidth = isSelected ? 1.15 : 1
            shadowOpacity = isSelected ? 0.16 : 0.14
            shadowRadius = 5
            shadowYOffset = 2
        } else if isSelected {
            badgeOpacity = 1
            strokeOpacity = 0.34
            strokeWidth = 1
            shadowOpacity = 0.06
            shadowRadius = 3
            shadowYOffset = 1
        } else {
            badgeOpacity = 0.92
            strokeOpacity = 0
            strokeWidth = 1
            shadowOpacity = 0
            shadowRadius = 0
            shadowYOffset = 2
        }
        // Held in every state so the description text keeps its contrast; hover and press show in the stroke and badge.
        rowFill = accent.opacity(0.22)
        badgeFill = deepAccent.opacity(badgeOpacity)
        stroke = accent.opacity(strokeOpacity)
        shadowColor = accent.opacity(shadowOpacity)
    }
}

/// The number badge, fill, hold sweep, stroke, shadow, press and hover that every answer row shares.
struct QuestionOptionChrome: ViewModifier {
    @Environment(\.panelScale) private var panelScale

    let index: Int
    let style: QuestionOptionStyle
    let sweepColor: Color
    /// How far the amber hold sweep has filled; nil when this row isn't being held.
    let holdProgress: CGFloat?
    let isHovered: Bool
    let isPressed: Bool
    let hoverEase: Animation?
    let pressAnimation: Animation?
    let onHover: (Bool) -> Void

    func body(content: Content) -> some View {
        HStack(alignment: .center, spacing: 9) {
            Text("\(index + 1)")
                .panelFont(size: 10, weight: .semibold) { $0.monospacedDigit() }
                .foregroundColor(ThemeStore.shared.resolved.palette.onAccent)
                .frame(width: 20, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: themedRadius(5), style: .continuous)
                        .fill(style.badgeFill)
                )
            content
        }
        .padding(.horizontal, 7 * panelScale)
        .padding(.vertical, 5 * panelScale)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous)
                .fill(style.rowFill)
                .overlay {
                    if let holdProgress {
                        // Light enough over the 22% tint that the label keeps its contrast at full sweep.
                        Rectangle()
                            .fill(sweepColor.opacity(0.25))
                            .scaleEffect(x: holdProgress, y: 1, anchor: .leading)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: themedRadius(8), style: .continuous)
                        .stroke(style.stroke, lineWidth: style.strokeWidth)
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: themedRadius(8)))
        .shadow(color: style.shadowColor, radius: style.shadowRadius, y: style.shadowYOffset)
        .brightness(isPressed ? 0.035 : 0)
        .scaleEffect(isPressed && pressAnimation != nil ? 0.985 : 1, anchor: .center)
        .onHover(perform: onHover)
        .animation(hoverEase, value: isHovered)
        .animation(pressAnimation, value: isPressed)
    }
}
