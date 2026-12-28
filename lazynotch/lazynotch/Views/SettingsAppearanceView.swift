import SwiftUI

struct SettingsAppearanceView: View {
    @Binding var path: [SettingsScreen]
    @AppStorage(AppSettings.showSpriteWhenIdleKey) private var showSpriteWhenIdle = true
    @AppStorage(AppSettings.showGitBranchAndPullRequestKey) private var showGitBranchAndPullRequest = true
    @AppStorage(AppSettings.hideInFullscreenKey) private var hideInFullscreen = false
    @AppStorage(AppSettings.hideDuringFullscreenVideoKey) private var hideDuringFullscreenVideo = false
    @AppStorage(AppSettings.ringProviderKey) private var ringProvider: AgentProvider?

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsKicker("Look")

            SettingsNavigationRow(
                icon: "swatchpalette",
                title: "Theme",
                value: ThemeStore.shared.currentPack.displayName
            ) {
                path.append(.themes)
            }

            PanelSizeRow()

            PanelZoomSettingsView()

            MainUsageBarSettingsView()

            SettingsKicker("Visibility")

            SettingsToggleRow(icon: "arrow.triangle.branch", title: "Show Git branch & PR", isOn: showGitBranchAndPullRequest, action: { showGitBranchAndPullRequest.toggle() })

            SettingsToggleRow(icon: "eye.slash", title: "Hide in fullscreen apps", isOn: hideInFullscreen, action: { hideInFullscreen.toggle() })

            // Hiding in every fullscreen app covers video too, so the narrower switch leaves.
            if !hideInFullscreen {
                SettingsToggleRow(icon: "play.rectangle", title: "Hide while a video plays in fullscreen", isOn: hideDuringFullscreenVideo, action: { hideDuringFullscreenVideo.toggle() })
            }

            SettingsKicker("Notch")

            ClosedNotchPreview()

            NotchLayoutSettingsView()

            SettingsNavigationRow(
                icon: "circle.dashed",
                title: "Usage ring",
                value: ringProvider?.displayName ?? String(localized: "Automatic")
            ) {
                path.append(.usageRing)
            }

            NotchlessShapeSettingsView()

            SettingsToggleRow(icon: "pip.exit", title: "Show ears when no agent is running", isOn: showSpriteWhenIdle, action: { showSpriteWhenIdle.toggle() })
        }
    }
}

private struct NotchlessShapeSettingsView: View {
    @AppStorage(AppSettings.usePillOnNotchlessScreensKey) private var usePill = false

    var body: some View {
        SettingsChoiceRow(title: "On screens without a notch", icon: "capsule", selection: $usePill, options: [false, true]) {
            $0 ? String(localized: "Pill") : String(localized: "Notch")
        }
    }
}

private struct PanelSizeRow: View {
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        SettingsRowView(icon: "arrow.left.and.right", title: "Panel size") { PanelSizeStepper() }
    }
}

private struct PanelZoomSettingsView: View {
    @AppStorage(AppSettings.expandedPanelScaleKey) private var scale = ExpandedPanelScale.automatic

    private var automaticName: String {
        ExpandedPanelScale.automatic.resolved(visibleScreenHeight: NotchPanelManager.shared.visibleScreenHeight).displayName
    }

    var body: some View {
        SettingsChoiceRow("Zoom", icon: "plus.magnifyingglass", $scale, name: \.displayName, hint: "Automatic picks \(automaticName) on this screen.")
    }
}

private struct MainUsageBarSettingsView: View {
    @AppStorage(AppSettings.mainUsageBarPeriodKey) private var period = MainUsageBarPeriod.session

    var body: some View {
        SettingsChoiceRow("Main usage bar", icon: "chart.bar.xaxis", $period, name: \.displayName, hint: "The usage bar at the foot of the panel.")
    }
}

private struct NotchLayoutSettingsView: View {
    private enum Side { case left, right }

    @AppStorage(AppSettings.notchLeftContentKey) private var leftRaw = NotchSlotContent.latest.rawValue
    @AppStorage(AppSettings.notchRightContentKey) private var rightRaw: String?
    @State private var isLeftExpanded = false
    @State private var isRightExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var left: NotchSlotContent { NotchSlotContent(rawValue: leftRaw) ?? .latest }
    private var right: NotchSlotContent { NotchSlotContent.right(rightRaw) }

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
        let options = NotchSlotContent.allCases.filter { $0 != .agenda || ExtensionID.day.isOn() }
        return SettingsPicker(rowCount: options.count) {
            ForEach(options) { option in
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
