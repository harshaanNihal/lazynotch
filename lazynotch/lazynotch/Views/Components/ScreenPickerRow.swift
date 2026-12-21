import SwiftUI

struct ScreenPickerRow: View {
    @ObservedObject var screenSelector: ScreenSelector
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            collapsedRow
            if screenSelector.isPickerExpanded {
                expandedPicker
            }
        }
        .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: screenSelector.isPickerExpanded)
    }

    private var collapsedRow: some View {
        SettingsPickerHeader(
            icon: "display",
            title: "Screen",
            value: currentSelectionLabel,
            isExpanded: screenSelector.isPickerExpanded,
            valueLineLimit: 1
        ) {
            screenSelector.isPickerExpanded.toggle()
        }
    }

    private var expandedPicker: some View {
        SettingsPicker(rowCount: 2 + screenSelector.availableScreens.count) {
            screenOptionRow(
                label: String(localized: "Automatic"),
                sublabel: String(localized: "Built-in or Main"),
                isSelected: screenSelector.selectionMode == .automatic
            ) {
                screenSelector.selectAutomatic()
                triggerWindowRecreation()
                collapseAfterDelay()
            }

            screenOptionRow(
                label: String(localized: "Follow active display"),
                sublabel: String(localized: "Display under pointer"),
                isSelected: screenSelector.selectionMode == .followActive
            ) {
                screenSelector.selectFollowActive()
                triggerWindowRecreation()
                collapseAfterDelay()
            }

            ForEach(screenSelector.availableScreens, id: \.self) { screen in
                screenOptionRow(
                    label: screen.localizedName,
                    sublabel: screenSublabel(for: screen),
                    isSelected: screenSelector.selectionMode == .specificScreen &&
                               screenSelector.isSelected(screen)
                ) {
                    screenSelector.selectScreen(screen)
                    triggerWindowRecreation()
                    collapseAfterDelay()
                }
            }
        }
    }

    private func screenOptionRow(
        label: String,
        sublabel: String?,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        SettingsPickerOption(
            title: label,
            subtitle: sublabel,
            isSelected: isSelected,
            trailing: isSelected ? AnyView(
                Image(systemName: "checkmark")
                    .panelIcon(size: 10, weight: .bold)
                    .foregroundColor(NightPalette.glowInk)
            ) : nil,
            action: action
        )
    }

    private var currentSelectionLabel: String {
        switch screenSelector.selectionMode {
        case .automatic:
            return String(localized: "Auto")
        case .followActive:
            return String(localized: "Follow active display")
        case .specificScreen:
            return screenSelector.selectedScreen?.localizedName ?? String(localized: "Auto")
        }
    }

    private func screenSublabel(for screen: NSScreen) -> String? {
        var parts: [String] = []
        if screen.isBuiltIn {
            parts.append(String(localized: "Built-in"))
        }
        if screen == NSScreen.main {
            parts.append(String(localized: "Main"))
        }
        return parts.isEmpty ? nil : parts.formatted(.list(type: .and, width: .narrow))
    }

    private func triggerWindowRecreation() {
        NotificationCenter.default.post(
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    private func collapseAfterDelay() {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            screenSelector.isPickerExpanded = false
        }
    }
}

#Preview {
    ScreenPickerRow(screenSelector: ScreenSelector.shared)
        .frame(width: 300)
        .padding()
        .background(Color.black)
}
