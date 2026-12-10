import AppKit
import SwiftUI

struct PlannerView: View {
    @AppStorage(PlannerSection.storageKey) private var section: PlannerSection = .today
    @Environment(\.panelScale) private var panelScale

    private let store = PlannerStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionSwitcher

            Group {
                switch section {
                case .today:
                    PlannerTodayView(store: store)
                case .focus:
                    PlannerFocusView()
                case .notes:
                    PlannerNotesView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .task { await store.refresh() }
    }

    private var sectionSwitcher: some View {
        PlannerSubTabs(selection: $section)
    }
}

/// Quiet text tabs with a sliding 2pt underline, like the top tab row.
struct PlannerSubTabs: View {
    @Binding var selection: PlannerSection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale
    @Namespace private var underline

    var body: some View {
        HStack(spacing: 18 * panelScale) {
            ForEach(PlannerSection.allCases, id: \.self) { section in
                let isSelected = selection == section
                Button { selection = section } label: {
                    Text(section.localizedTitle)
                        .panelFont(size: 12, weight: .semibold, design: .rounded)
                        .foregroundColor(isSelected ? NightPalette.ink : TerminalColors.secondaryText)
                        .lineLimit(1)
                        .padding(.vertical, 5 * panelScale)
                        .overlay(alignment: .bottom) {
                            if isSelected {
                                Rectangle()
                                    .fill(NightPalette.ink)
                                    .frame(height: 2)
                                    .matchedGeometryEffect(id: "underline", in: underline)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityLabel(section.localizedTitle)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: selection)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Shared pieces

struct PlannerSectionHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let trailing: () -> Trailing

    init(title: LocalizedStringKey, @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack {
            Text(title)
                .panelKicker()
                .accessibilityAddTraits(.isHeader)
            Spacer()
            trailing()
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 4)
    }
}

struct PlannerEmptyLabel: View {
    let text: LocalizedStringKey

    var body: some View {
        Text(text)
            .panelFont(size: 11)
            .foregroundColor(TerminalColors.dimmedText)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
    }
}

struct PlannerAccessDeniedView: View {
    let message: LocalizedStringKey
    let privacyAnchor: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(message)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            PlannerTextButton(title: "Open System Settings") {
                guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(privacyAnchor)") else { return }
                NSWorkspace.shared.open(url)
            }
        }
    }
}

/// A calm text action: no pill, underlined on hover.
struct PlannerTextButton: View {
    let title: LocalizedStringKey
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .panelFont(size: 12, weight: .semibold)
                .underline(isHovered)
                .foregroundColor(TerminalColors.primaryText)
                .widenHitArea(h: 4, v: 5)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

struct UndoToast: View {
    let text: LocalizedStringKey
    let textWeight: Font.Weight
    let undoLabel: String
    let undo: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Text(text)
                .panelFont(size: 11, weight: textWeight)
                .foregroundColor(TerminalColors.secondaryText)
            Button("Undo", action: undo)
                .buttonStyle(.plain)
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.primaryText)
                .widenHitArea(h: 6, v: 5)
                .accessibilityLabel(undoLabel)
        }
    }
}
