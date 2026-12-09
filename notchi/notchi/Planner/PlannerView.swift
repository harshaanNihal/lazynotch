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
        SegmentedChoice(
            options: PlannerSection.allCases,
            selection: $section,
            name: { $0.localizedTitle },
            expands: true
        )
        .overlay(alignment: .bottom) { selectedUnderline }
    }

    /// The selected well is 1.02:1 on Night's top gradient, so the selected tab also gets a rule that isn't colour alone.
    private var selectedUnderline: some View {
        GeometryReader { proxy in
            let count = CGFloat(PlannerSection.allCases.count)
            let index = CGFloat(PlannerSection.allCases.firstIndex(of: section) ?? 0)
            let width = (proxy.size.width - 2 * (count - 1)) / count
            RoundedRectangle(cornerRadius: 1)
                .fill(TerminalColors.secondaryText)
                .frame(width: 14, height: 2)
                .position(x: index * (width + 2) + width / 2, y: proxy.size.height - 3)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
                .panelFont(size: 11, weight: .semibold)
                .foregroundColor(TerminalColors.secondaryText)
            Spacer()
            trailing()
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 2)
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

            PanelPillButton(title: "Open System Settings", systemImage: "gearshape") {
                guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(privacyAnchor)") else { return }
                NSWorkspace.shared.open(url)
            }
        }
        .padding(.horizontal, 6)
    }
}

extension View {
    /// Grows the click area by `h`/`v` on each side without moving anything.
    func widenHitArea(h: CGFloat = 0, v: CGFloat = 0) -> some View {
        padding(.horizontal, h).padding(.vertical, v).contentShape(Rectangle())
            .padding(.horizontal, -h).padding(.vertical, -v)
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
