import AppKit
import SwiftUI

/// Compact inline health status line shown under a provider or Claude account row in Settings.
struct HookHealthRow: View {
    let item: HookHealthItem
    let onReconnect: () -> Void

    private static let lightSize: CGFloat = 6

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(lightColor)
                .frame(width: Self.lightSize * SettingsLayout.scale, height: Self.lightSize * SettingsLayout.scale)
                .accessibilityHidden(true)

            // The relative time is minute-grained, so one tick a minute keeps "Last event 4 min. ago" honest.
            TimelineView(.everyMinute) { context in
                Text(reasonText(now: context.date))
                    .panelFont(size: 10)
                    .monospacedDigit()
                    .foregroundColor(item.state.isBroken ? TerminalColors.red : TerminalColors.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 4)

            if item.isReconnectable {
                let reconnectShape = RoundedRectangle(cornerRadius: themedRadius(11), style: .continuous)
                Button(action: onReconnect) {
                    Text("Reconnect")
                        .panelFont(size: 10, weight: .semibold)
                        .foregroundColor(NightPalette.ground)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(reconnectShape.fill(TerminalColors.red))
                        .frame(minHeight: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(String(localized: "Reconnect hooks"))
            }
        }
        .padding(.leading, SettingsLayout.pickerOptionHorizontalPadding + 16 * SettingsLayout.scale)
        .padding(.trailing, SettingsLayout.pickerOptionHorizontalPadding)
        .padding(.bottom, 2 * SettingsLayout.scale)
    }

    private var lightColor: Color {
        switch item.state {
        case .healthy: NightPalette.glowInk
        case .broken: TerminalColors.red
        case .unknown: NightPalette.slate
        }
    }

    private func reasonText(now: Date) -> String {
        switch item.state {
        case .healthy:
            if let lastEventAt = item.lastEventAt {
                let relative = RelativeDateTimeFormatter.hookHealth.localizedString(for: lastEventAt, relativeTo: now)
                return String(localized: "Last event \(relative)")
            }
            return String(localized: "No events yet")
        case .broken(let reason), .unknown(let reason):
            return reason
        }
    }
}

struct HookDiagnosticsCopyButton: View {
    @State private var didCopy = false

    var body: some View {
        Button(action: copyDiagnostics) {
            HStack(spacing: 4) {
                Image(systemName: didCopy ? "checkmark" : "doc.on.doc")
                    .panelFont(size: 10, weight: .medium)
                Text(didCopy ? "Copied" : "Copy diagnostics")
                    .panelFont(size: 10, weight: .medium)
            }
            .foregroundColor(didCopy ? NightPalette.glowInk : TerminalColors.secondaryText)
            .padding(.horizontal, SettingsLayout.pickerOptionHorizontalPadding)
            .padding(.vertical, 3 * SettingsLayout.scale)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Copy diagnostics"))
    }

    private func copyDiagnostics() {
        let report = HookHealthService.shared.diagnosticsReport()
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(report, forType: .string)
        didCopy = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            didCopy = false
        }
    }
}

private extension RelativeDateTimeFormatter {
    static let hookHealth: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()
}
