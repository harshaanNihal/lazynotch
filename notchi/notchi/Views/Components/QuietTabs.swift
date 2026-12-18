import SwiftUI

struct QuietTabItem<ID: Hashable>: Identifiable {
    let id: ID
    let title: String
    /// A small lime dot after the title, announced as "new".
    var showsDot = false
    /// A dragged file dwelling on the tab opens it, as a Dock folder does.
    var springsOpen = false
    /// Spoken after the title and shown as the tooltip, for example the tab's shortcut.
    var hint: String? = nil
}

enum QuietTabsSize {
    case top, regular, compact

    var fontSize: CGFloat { self == .regular ? 12 : 11 }
    var spacing: CGFloat { switch self { case .top: 2; case .regular: 18; case .compact: 14 } }
    var horizontalPadding: CGFloat { self == .top ? 10 : 0 }
    var verticalPadding: CGFloat { self == .top ? 4 : 5 }
}

/// Left-aligned semibold rounded text tabs: the selected one in ink with a 2pt underline that slides with `Motion.select`.
struct QuietTabs<ID: Hashable>: View {
    let items: [QuietTabItem<ID>]
    @Binding var selection: ID
    var size: QuietTabsSize = .regular
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @Namespace private var underline

    var body: some View {
        HStack(spacing: size.spacing * panelScale) {
            ForEach(items) { item in
                QuietTab(item: item, isSelected: selection == item.id, size: size, namespace: underline) {
                    selection = item.id
                }
            }
        }
        // Not a trailing Spacer: it would add one more gap, so a fixedSize switch stopped short of the page margin.
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: selection)
        .accessibilityElement(children: .contain)
    }
}

private struct QuietTab<ID: Hashable>: View {
    let item: QuietTabItem<ID>
    let isSelected: Bool
    let size: QuietTabsSize
    let namespace: Namespace.ID
    let action: () -> Void
    @State private var isHovered = false
    @State private var isSpringTarget = false
    @State private var springTask: Task<Void, Never>?
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: themedRadius(11 * panelScale))
        let labelColor: Color = if !isEnabled {
            isSelected ? TerminalColors.secondaryText : TerminalColors.dimmedText
        } else {
            isSelected || isHovered ? NightPalette.ink : TerminalColors.secondaryText
        }
        let underlineColor = isEnabled ? NightPalette.ink : TerminalColors.secondaryText
        Button(action: action) {
            HStack(spacing: 4) {
                Text(item.title)
                    .panelFont(size: size.fontSize, weight: .semibold, design: .rounded)
                    .foregroundColor(labelColor)
                    .lineLimit(1)
                if item.showsDot {
                    Circle()
                        .fill(NightPalette.glowInk)
                        .frame(width: 5 * panelScale, height: 5 * panelScale)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, size.verticalPadding * panelScale)
            .overlay(alignment: .bottom) {
                if isSelected {
                    Rectangle()
                        .fill(underlineColor)
                        .frame(height: 2)
                        // The top row's 4 pt label-to-underline gap, whatever the row's padding: no tab row sits lower.
                        .padding(.bottom, (size.verticalPadding - QuietTabsSize.top.verticalPadding) * panelScale)
                        .matchedGeometryEffect(id: "underline", in: namespace)
                }
            }
            .padding(.horizontal, size.horizontalPadding * panelScale)
            .contentShape(shape)
            .overlay {
                if isSpringTarget { shape.strokeBorder(TerminalColors.secondaryText, lineWidth: 1) }
            }
        }
        .buttonStyle(PressableButtonStyle())
        .onHover { isHovered = $0 }
        .dropDestination(for: URL.self) { _, _ in false } isTargeted: { springOpen(isOver: $0) }
        .accessibilityLabel(item.title)
        .accessibilityHint(item.hint ?? "")
        .help(item.hint ?? "")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(item.showsDot ? String(localized: "new") : "")
    }

    /// A short dwell so a drag only passing over doesn't switch tabs; instant under Reduce Motion.
    private func springOpen(isOver: Bool) {
        springTask?.cancel()
        isSpringTarget = isOver && item.springsOpen
        guard isSpringTarget else { return }
        let dwells = Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion) != nil
        springTask = Task { @MainActor in
            if dwells { try? await Task.sleep(for: .milliseconds(400)) }
            guard !Task.isCancelled else { return }
            isSpringTarget = false
            action()
        }
    }
}
