import SwiftUI

/// Every feature beyond Fleet with one switch, grouped by where it shows. Clicking a row opens its picture in place.
struct ExtensionsSettingsView: View {
    @Binding var path: [SettingsScreen]
    /// Bumped on any defaults change, so the rows follow a switch flipped elsewhere (Setup, Privacy).
    @State private var revision = 0
    @State private var opened: ExtensionID?
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(path: Binding<[SettingsScreen]>, opened: ExtensionID? = .day) {
        _path = path
        _opened = State(initialValue: opened)
    }

    var body: some View {
        let _ = revision
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            SettingsPageHeader(String(localized: "Extensions")) {
                Text("\(Extensions.all.filter { $0.id.isOn() }.count) of \(Extensions.all.count) on")
                    .panelFont(size: 12)
                    .foregroundColor(TerminalColors.secondaryText)
            }
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(ExtensionGroup.allCases, id: \.self) { group in
                            Text(group.title)
                                .panelFont(size: 12, weight: .semibold)
                                .foregroundColor(TerminalColors.secondaryText)
                                .accessibilityAddTraits(.isHeader)
                                .padding(.top, (group == .panel ? 0 : 14) * panelScale)
                                .padding(.bottom, 4 * panelScale)
                            ForEach(Extensions.all.filter { $0.id.group == group }) { feature in
                                ExtensionRow(feature: feature, isOpen: opened == feature.id, path: $path) { toggle(feature.id, scroll) }
                                    .id(feature.id)
                            }
                        }
                        Extensions.pluginRows
                    }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .contentMargins(.bottom, 12 * panelScale, for: .scrollContent)
                .contentMargins(.top, 10 * panelScale, for: .scrollContent)
                .panelScrollFade(scale: panelScale, bottomClearance: 12 * panelScale)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in revision &+= 1 }
    }

    private func toggle(_ id: ExtensionID, _ scroll: ScrollViewProxy) {
        withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
            opened = opened == id ? nil : id
            // No anchor: it scrolls only as far as the picture needs.
            if opened == id { scroll.scrollTo(id) }
        }
    }
}

private struct ExtensionRow: View {
    let feature: FeatureExtension
    let isOpen: Bool
    @Binding var path: [SettingsScreen]
    let toggle: () -> Void
    @State private var isHovered = false
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        let on = feature.id.isOn()
        let blocked = !on && !feature.isAvailable()
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10 * panelScale) {
                Button(action: toggle) {
                    HStack(spacing: 11 * panelScale) {
                        tile(on)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(feature.name).panelFont(size: 13, weight: .semibold).foregroundColor(TerminalColors.primaryText)
                            Text(note(on, blocked)).panelFont(size: 11).foregroundColor(TerminalColors.secondaryText)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityHint(isOpen ? Text("Hides its picture") : Text("Shows its picture"))

                if on || feature.settingsWhenOff, let screen = feature.settings {
                    let label = String(localized: "\(feature.name) settings")
                    Button { path.append(screen) } label: {
                        Image(systemName: "gearshape")
                            .panelIcon(size: 13)
                            .foregroundColor(TerminalColors.secondaryText)
                            .frame(width: 28 * panelScale, height: 28 * panelScale)
                            .contentShape(Circle())
                    }
                    .buttonStyle(PressableButtonStyle())
                    .help(label)
                    .accessibilityLabel(label)
                }

                Button { Extensions.set(feature.id, on: !on) } label: {
                    ToggleSwitch(isOn: on).frame(minHeight: 28 * panelScale).contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(blocked)
                .opacity(blocked ? 0.4 : 1)
                .accessibilityLabel(feature.name)
                .accessibilityValue(on ? Text("On") : Text("Off"))
                .accessibilityAddTraits(.isToggle)
            }
            .padding(.vertical, 6 * panelScale)
            .padding(.horizontal, 8 * panelScale)
            .background(
                RoundedRectangle(cornerRadius: themedRadius(10 * panelScale), style: .continuous)
                    .fill(isHovered ? TerminalColors.hoverBackground : .clear)
            )
            .padding(.horizontal, -8 * panelScale)
            .onHover { isHovered = $0 }

            if isOpen {
                ExtensionPicture(id: feature.id)
                    .padding(.top, 3 * panelScale)
                    .padding(.bottom, 6 * panelScale)
                    .transition(.opacity)
            }
        }
    }

    /// Why it can't be turned on, or what turning it off would cost, before what it does.
    private func note(_ on: Bool, _ blocked: Bool) -> String {
        if blocked, let requirement = feature.requirement { return requirement }
        return (on ? feature.offWarning() : nil) ?? feature.summary
    }

    private func tile(_ on: Bool) -> some View {
        Image(systemName: feature.symbol)
            .panelIcon(size: 13, weight: .medium)
            .foregroundColor(on ? NightPalette.glowInk : TerminalColors.secondaryText)
            .frame(width: 30 * panelScale, height: 30 * panelScale)
            .background(RoundedRectangle(cornerRadius: themedRadius(8 * panelScale), style: .continuous).fill(TerminalColors.hoverBackground))
            .accessibilityHidden(true)
    }
}
