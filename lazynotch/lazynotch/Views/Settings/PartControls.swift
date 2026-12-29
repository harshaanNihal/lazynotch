import SwiftUI

/// Equal columns of `PartCell`s, tops aligned so a two-line name doesn't push its picture down.
extension EnvironmentValues {
    /// The most choices side by side, for a column too narrow for five.
    @Entry var partGridLimit = 5
}

struct PartGrid<Content: View>: View {
    let columns: Int
    @ViewBuilder let content: () -> Content
    @Environment(\.panelScale) private var panelScale
    @Environment(\.partGridLimit) private var limit

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7 * panelScale, alignment: .top), count: min(columns, limit)), spacing: 9 * panelScale, content: content)
            // The selection ring is drawn outside the picture.
            .padding(3)
    }
}

/// One choice of a theme part: a small picture with its name below, ringed while it is in use.
struct PartCell<Picture: View>: View {
    let label: String
    var hint: String?
    let isSelected: Bool
    var height: CGFloat = 40
    var onHover: ((Bool) -> Void)?
    let action: () -> Void
    @ViewBuilder let picture: () -> Picture
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    init(
        label: String, hint: String? = nil, isSelected: Bool, height: CGFloat = 40, onHover: ((Bool) -> Void)? = nil,
        action: @escaping () -> Void, @ViewBuilder picture: @escaping () -> Picture
    ) {
        self.label = label
        self.hint = hint
        self.isSelected = isSelected
        self.height = height
        self.onHover = onHover
        self.action = action
        self.picture = picture
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: themedRadius(9 * panelScale), style: .continuous)
        Button(action: action) {
            VStack(spacing: 4 * panelScale) {
                // An overlay, so a picture wider than its column can't widen it.
                Color.black
                    .frame(height: height * panelScale)
                    .overlay { picture() }
                    .clipShape(shape)
                    .overlay(shape.strokeBorder(NightPalette.ink.opacity(isHovered ? 0.28 : 0.12), lineWidth: 1))
                    .overlay(shape.inset(by: -2).stroke(isSelected ? NightPalette.glowInk : .clear, lineWidth: 2))
                Text(label)
                    .panelFont(size: 10, weight: isSelected ? .semibold : .regular)
                    .foregroundColor(isSelected || isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let hint {
                    Text(hint)
                        .panelFont(size: 10)
                        .foregroundColor(TerminalColors.dimmedText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0; onHover?($0) }
        .accessibilityLabel(label)
        .accessibilityHint(hint ?? "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// An icon over a name, one of a row of equal tabs: the parts of a theme, and whose mascot is being picked.
struct PartTab<Picture: View>: View {
    let title: String
    let isSelected: Bool
    /// A line of a column, not a tab in a row.
    let isRow: Bool
    let action: () -> Void
    @ViewBuilder let picture: () -> Picture
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    init(title: String, isSelected: Bool, isRow: Bool = false, action: @escaping () -> Void, @ViewBuilder picture: () -> Picture) {
        self.title = title
        self.isSelected = isSelected
        self.isRow = isRow
        self.action = action
        let view = picture()
        self.picture = { view }
    }

    var body: some View {
        let layout = isRow ? AnyLayout(HStackLayout(spacing: 8 * panelScale)) : AnyLayout(VStackLayout(spacing: 3 * panelScale))
        Button(action: action) {
            layout {
                picture().frame(width: isRow ? 20 * panelScale : nil, height: 20 * panelScale)
                Text(title)
                    .panelFont(size: isRow ? 12 : 10, weight: isSelected ? .semibold : .regular)
                    .foregroundColor(isSelected || isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, alignment: isRow ? .leading : .center)
            .padding(.horizontal, isRow ? 8 * panelScale : 0)
            .padding(.vertical, (isRow ? 4 : 5) * panelScale)
            .background(
                RoundedRectangle(cornerRadius: themedRadius(9 * panelScale), style: .continuous)
                    .fill(isSelected || isHovered ? TerminalColors.hoverBackground : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
