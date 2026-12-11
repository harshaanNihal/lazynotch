import SwiftUI

/// One light per watched local service in the Fleet view; clicking one opens it in the browser.
struct LocalServiceLightsView: View {
    private let monitor = LocalServiceMonitor.shared
    @Environment(\.openURL) private var openURL
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        if !monitor.services.isEmpty {
            ScrollView(.horizontal) {
                HStack(spacing: 10 * panelScale) {
                    ForEach(monitor.services) { service in
                        light(for: service, status: monitor.status(of: service))
                    }
                }
            }
            .scrollIndicators(.never)
            .padding(.horizontal, 12 * panelScale)
            .padding(.bottom, 4 * panelScale)
        }
    }

    private func light(for service: LocalService, status: LocalServiceStatus) -> some View {
        Button(action: { openURL(service.url) }) {
            HStack(spacing: 4 * panelScale) {
                LocalServiceStatusLight(status: status)
                    .accessibilityHidden(true)
                Text(verbatim: service.name)
                    .panelFont(size: 11, weight: .medium)
                    .foregroundColor(TerminalColors.secondaryText)
                    .lineLimit(1)
            }
            .frame(minHeight: 24 * panelScale)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .help(service.url.absoluteString)
        .accessibilityLabel(Text(verbatim: "\(service.name), \(Self.statusLabel(for: status))"))
    }

    static func color(for status: LocalServiceStatus) -> Color {
        switch status {
        case .up: NightPalette.glowInk
        case .down: TerminalColors.red
        case .unknown: NightPalette.slate
        }
    }

    private static func statusLabel(for status: LocalServiceStatus) -> String {
        switch status {
        case .up: String(localized: "up")
        case .down: String(localized: "down")
        case .unknown: String(localized: "not checked yet")
        }
    }
}
