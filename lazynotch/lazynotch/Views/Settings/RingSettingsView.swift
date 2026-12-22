import SwiftUI

/// Appearance › Usage ring: whose limit the closed-notch ring shows, under a preview of what it reads now.
struct RingSettingsView: View {
    @AppStorage(AppSettings.ringProviderKey) private var ringProvider: AgentProvider?
    @AppStorage(AppSettings.notchLeftContentKey) private var leftRaw = NotchSlotContent.latest.rawValue
    @AppStorage(AppSettings.notchRightContentKey) private var rightRaw = NotchSlotContent.ring.rawValue
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            ClosedNotchPreview(showsRealRing: true)

            Text(reading)
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)

            SettingsKicker("Show")

            SettingsPicker(rowCount: AgentProvider.allCases.count + 1) {
                option(nil)
                ForEach(AgentProvider.allCases, id: \.self) { option($0) }
            }
        }
    }

    /// The line under the preview, from the same services and choice the ring is drawn from.
    private var reading: String {
        let provider = ringProvider ?? AppSettings.lastUsedAgentProvider
        return Self.reading(
            content: CollapsedRing.content(for: nil, only: ringProvider),
            window: UsageWindow.tightest(defaultClaude: .shared, codex: .shared, devin: .shared, preferring: provider, only: ringProvider),
            provider: provider,
            choice: ringProvider,
            slots: [NotchSlotContent(rawValue: leftRaw) ?? .latest, NotchSlotContent(rawValue: rightRaw) ?? .ring]
        )
    }

    /// `content` is what the ring draws and `window` the fresh window behind it, if one is.
    static func reading(
        content: NotchContentView.CollapsedRingContent?,
        window: UsageWindow?,
        provider: AgentProvider,
        choice: AgentProvider?,
        slots: [NotchSlotContent]
    ) -> String {
        // The agenda ear shows the ring while Day has nothing for it.
        guard slots.contains(where: { $0 == .ring || $0 == .agenda || $0 == .line }) else {
            return String(localized: "The ring is off. Turn it on with Notch left or Notch right.")
        }
        switch content {
        case .percentage(let value):
            if let window {
                return String(localized: "\(window.name), \(min(max(window.percentage, 0), 100))%")
            }
            // No fresh window: this is the provider's last reading, held over.
            return String(localized: "\(provider.displayName), \(min(max(value, 0), 100))% (out of date)")
        case .unlimited:
            return String(localized: "\(provider.displayName) has no limit")
        case nil:
            guard let choice else { return String(localized: "No limit reported, so the ring is hidden.") }
            return String(localized: "\(choice.displayName) reports no limit, so the ring is hidden.")
        }
    }

    private func option(_ provider: AgentProvider?) -> some View {
        SettingsPickerOption(
            title: provider?.displayName ?? String(localized: "Automatic"),
            subtitle: provider == nil ? String(localized: "The fullest limit of every provider") : nil,
            isSelected: ringProvider == provider,
            leading: AnyView(marker(provider))
        ) {
            ringProvider = provider
        }
    }

    /// The provider's dot; Automatic gets a glyph in the same column, so the titles line up.
    private func marker(_ provider: AgentProvider?) -> some View {
        Group {
            if let provider {
                Circle()
                    .fill(provider.accentColor)
                    .frame(width: 6 * panelScale, height: 6 * panelScale)
            } else {
                Image(systemName: "sparkle")
                    .panelIcon(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
            }
        }
        .frame(width: 12 * panelScale)
        .accessibilityHidden(true)
    }
}
