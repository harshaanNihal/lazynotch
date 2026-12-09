import SwiftUI

struct SettingsAppearanceView: View {
    @Binding var path: [SettingsScreen]
    @AppStorage(AppSettings.showSpriteWhenIdleKey) private var showSpriteWhenIdle = true
    @AppStorage(AppSettings.showGitBranchAndPullRequestKey) private var showGitBranchAndPullRequest = true
    @AppStorage(AppSettings.hideInFullscreenKey) private var hideInFullscreen = false
    @AppStorage(AppSettings.liveEarsKey) private var liveEars = false

    init(path: Binding<[SettingsScreen]> = .constant([])) {
        _path = path
    }

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            ClosedNotchPreview()

            Button(action: { path.append(.themes) }) {
                SettingsRowView(icon: "swatchpalette", title: "Theme") {
                    HStack(spacing: 6) {
                        Text(verbatim: ThemeStore.shared.currentPack.displayName)
                            .panelFont(size: 11)
                            .foregroundColor(TerminalColors.secondaryText)
                        Image(systemName: "chevron.right")
                            .panelFont(size: 9, weight: .semibold)
                            .foregroundColor(TerminalColors.dimmedText)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Theme"))
            .accessibilityValue(ThemeStore.shared.currentPack.displayName)

            PanelSizeSettingsView()

            MainUsageBarSettingsView()

            NotchlessShapeSettingsView()

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            SettingsToggleRow(icon: "pip.exit", title: "Show ears when no agent is running", isOn: showSpriteWhenIdle, action: { showSpriteWhenIdle.toggle() })

            SettingsToggleRow(icon: "arrow.triangle.branch", title: "Show Git branch & PR", isOn: showGitBranchAndPullRequest, action: { showGitBranchAndPullRequest.toggle() })

            SettingsToggleRow(icon: "eye.slash", title: "Hide in fullscreen apps", isOn: hideInFullscreen, action: { hideInFullscreen.toggle() })

            SettingsToggleRow(icon: "text.line.first.and.arrowtriangle.forward", title: "Live ears: show agent name and status beside the notch", isOn: liveEars, action: { liveEars.toggle() })

            SettingsRowView(icon: "play.circle", title: "Preview ears") {
                PanelPillButton(title: "Preview", systemImage: "play.fill") { EarReadoutController.shared.preview() }
            }

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            EdgeGlowSettingsView()

            Color.clear.frame(height: SettingsLayout.sectionSpacing)

            NotchLayoutSettingsView()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .scrollIndicators(.never)
    }
}

private struct NotchlessShapeSettingsView: View {
    @AppStorage(AppSettings.usePillOnNotchlessScreensKey) private var usePill = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "capsule", title: "On screens without a notch") { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            SegmentedChoice(
                options: [false, true],
                selection: Binding(get: { usePill }, set: { usePill = $0 }),
                name: { $0 ? String(localized: "Pill") : String(localized: "Notch") },
                title: "On screens without a notch"
            )
        }
    }
}

private struct PanelSizeSettingsView: View {
    @AppStorage(AppSettings.expandedPanelScaleKey) private var scaleRaw = ExpandedPanelScale.automatic.rawValue

    private var scale: ExpandedPanelScale { ExpandedPanelScale(rawValue: scaleRaw) ?? .automatic }

    private var automaticName: String {
        ExpandedPanelScale.automatic.resolved(visibleScreenHeight: NotchPanelManager.shared.visibleScreenHeight).displayName
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "arrow.up.left.and.arrow.down.right", title: "Panel size") { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            SegmentedChoice(
                options: ExpandedPanelScale.allCases,
                selection: Binding(get: { scale }, set: { AppSettings.expandedPanelScale = $0 }),
                name: { $0.displayName },
                title: "Panel size",
                hint: "Automatic picks \(automaticName) on this screen."
            )
        }
    }
}

private struct MainUsageBarSettingsView: View {
    @AppStorage(AppSettings.mainUsageBarPeriodKey) private var periodRaw = MainUsageBarPeriod.session.rawValue

    private var period: MainUsageBarPeriod { AppSettings.mainUsageBarPeriod(fromRaw: periodRaw) }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingsRowView(icon: "chart.bar.xaxis", title: "Main usage bar") { EmptyView() }
                .accessibilityAddTraits(.isHeader)
            SegmentedChoice(
                options: MainUsageBarPeriod.allCases,
                selection: Binding(get: { period }, set: { AppSettings.mainUsageBarPeriod = $0 }),
                name: { $0.displayName },
                title: "Main usage bar"
            )
        }
    }
}

private struct NotchLayoutSettingsView: View {
    private enum Side { case left, right }

    @AppStorage(AppSettings.notchLeftContentKey) private var leftRaw = NotchSlotContent.ring.rawValue
    @AppStorage(AppSettings.notchRightContentKey) private var rightRaw = NotchSlotContent.latest.rawValue
    @State private var isLeftExpanded = false
    @State private var isRightExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var left: NotchSlotContent { NotchSlotContent(rawValue: leftRaw) ?? .ring }
    private var right: NotchSlotContent { NotchSlotContent(rawValue: rightRaw) ?? .latest }

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            sideRow(.left, icon: "rectangle.lefthalf.filled", title: "Notch left", isExpanded: $isLeftExpanded)
            sideRow(.right, icon: "rectangle.righthalf.filled", title: "Notch right", isExpanded: $isRightExpanded)
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: isLeftExpanded)
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: isRightExpanded)
    }

    @ViewBuilder
    private func sideRow(_ side: Side, icon: String, title: LocalizedStringKey, isExpanded: Binding<Bool>) -> some View {
        let selection = side == .left ? left : right
        VStack(alignment: .leading, spacing: 0) {
            SettingsPickerHeader(
                icon: icon,
                title: title,
                value: selection.displayName,
                isExpanded: isExpanded.wrappedValue
            ) {
                isExpanded.wrappedValue.toggle()
            }

            if isExpanded.wrappedValue {
                picker(side)
            }
        }
    }

    private func picker(_ side: Side) -> some View {
        SettingsPicker(rowCount: NotchSlotContent.allCases.count) {
            ForEach(NotchSlotContent.allCases) { option in
                optionRow(side, option: option)
            }
        }
    }

    private func optionRow(_ side: Side, option: NotchSlotContent) -> some View {
        let selection = side == .left ? left : right
        let other = side == .left ? right : left
        let isSelected = selection == option
        return SettingsPickerOption(
            title: option.displayName,
            isSelected: isSelected,
            hint: pickHint(option: option, isSelected: isSelected, other: other)
        ) {
            select(option, for: side)
        }
    }

    private func pickHint(option: NotchSlotContent, isSelected: Bool, other: NotchSlotContent) -> String? {
        guard !isSelected else { return nil }
        if option == other, other != .nothing { return String(localized: "Swap") }
        if NotchSlotContent.conflict(option, other) { return String(localized: "Replace") }
        return nil
    }

    private func select(_ option: NotchSlotContent, for side: Side) {
        switch side {
        case .left:
            AppSettings.notchLeftContent = option
            isLeftExpanded = false
        case .right:
            AppSettings.notchRightContent = option
            isRightExpanded = false
        }
    }

}
