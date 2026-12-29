import SwiftUI

/// Where an extension shows, which is how the Extensions page groups them.
nonisolated enum ExtensionGroup: CaseIterable, Sendable {
    case panel, tools, agents, notch

    var title: String {
        switch self {
        case .panel: String(localized: "In the panel")
        case .tools: String(localized: "On the Tools page")
        case .agents: String(localized: "For your agents")
        case .notch: String(localized: "Around the notch")
        }
    }
}

nonisolated extension ExtensionID {
    var group: ExtensionGroup {
        switch self {
        case .day, .music, .screens, .rewrite, .shelf: .panel
        case .search, .controls, .timers, .clipboard, .system, .quickTools: .tools
        case .dispatch, .spend, .agentTools, .localServices, .phone: .agents
        case .edgeGlow, .voice, .mascots: .notch
        }
    }

    /// Its picture from the app with sample data; nil is drawn by `ExtensionPicture`.
    var picture: String? {
        switch self {
        case .day: "ext-day"
        case .music: "ext-music"
        case .screens: "ext-screens"
        case .rewrite: "ext-rewrite"
        case .dispatch: "ext-dispatch"
        case .spend: "ext-usage"
        case .edgeGlow: "ext-edge-glow"
        case .shelf, .agentTools, .localServices, .phone, .voice, .mascots, .search, .controls, .timers, .clipboard, .system, .quickTools: nil
        }
    }
}

/// What an extension looks like: a picture of the app, or a small drawing where there is none. Its colours are
/// the pictures' own (Night's), whatever theme is on.
struct ExtensionPicture: View {
    let id: ExtensionID
    static let height: CGFloat = 158
    @Environment(\.panelScale) private var panelScale

    private static let palette = ThemePack.night.palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: themedRadius(12 * panelScale), style: .continuous)
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: Self.height * panelScale)
            .overlay(alignment: id == .edgeGlow ? .center : .top) { content }
            .background(LinearGradient(colors: [Self.palette.slateDeep, Self.palette.ground], startPoint: .top, endPoint: .bottom))
            .clipShape(shape)
            .overlay(shape.strokeBorder(NightPalette.ink.opacity(0.12), lineWidth: 1))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var content: some View {
        if let picture = id.picture {
            Image(picture).resizable().aspectRatio(contentMode: id == .edgeGlow ? .fit : .fill)
        } else {
            scene
        }
    }

    // MARK: Drawings

    @ViewBuilder
    private var scene: some View {
        switch id {
        case .shelf:
            notch(width: 230) {
                VStack(spacing: 8) {
                    HStack(spacing: 22) {
                        ForEach(["doc.fill", "photo", "folder.fill"], id: \.self) { Image(systemName: $0).font(.system(size: 24 * panelScale)) }
                    }
                    line("3 files, kept until you remove them", dim: true)
                }
                .frame(maxWidth: .infinity)
            }
        case .agentTools:
            notch(width: 260) {
                VStack(alignment: .leading, spacing: 2) {
                    line("Tests are green").fontWeight(.semibold)
                    line("A note from web-app", dim: true)
                }
            }
        case .localServices:
            notch(width: 250) {
                VStack(spacing: 7) {
                    ForEach([("web-app", "3000", true), ("api", "8080", true), ("docs", "4321", false)], id: \.0) { name, port, isUp in
                        HStack(spacing: 8) {
                            Circle().fill(isUp ? Self.palette.aliveInk : Self.palette.inkDim).frame(width: 8, height: 8)
                            Text(verbatim: name)
                            Spacer()
                            Text(verbatim: port).foregroundColor(Self.palette.inkSecondary)
                        }
                    }
                }
            }
        case .voice:
            notch(width: 270) {
                VStack(spacing: 6) {
                    Image(systemName: "waveform").font(.system(size: 20 * panelScale)).foregroundColor(Self.palette.aliveInk)
                    line("Move the sign-in button up")
                }
                .frame(maxWidth: .infinity)
            }
        case .search:
            notch(width: 260) {
                VStack(alignment: .leading, spacing: 7) {
                    row("magnifyingglass", Text(verbatim: "cal"))
                    row("app", Text(verbatim: "Calendar"))
                    row("doc", Text(verbatim: "Calendar 2027.pdf"), dim: true)
                }
            }
        case .controls:
            notch(width: 250) {
                VStack(spacing: 9) {
                    ForEach([("speaker.wave.2.fill", 0.6), ("sun.max.fill", 0.8)], id: \.0) { symbol, share in
                        HStack(spacing: 9) {
                            Image(systemName: symbol).frame(width: 18 * panelScale)
                            bar(share)
                        }
                    }
                }
            }
        case .timers:
            notch(width: 230) {
                HStack {
                    row("timer", Text("Tea"))
                    Spacer()
                    Text(verbatim: "4:32").monospacedDigit().foregroundColor(Self.palette.aliveInk)
                }
            }
        case .clipboard:
            notch(width: 270) {
                VStack(alignment: .leading, spacing: 7) {
                    row("doc.on.clipboard", Text(verbatim: "https://example.com/notes"))
                    row("doc.on.clipboard", Text(verbatim: "npm run build"), dim: true)
                }
            }
        case .system:
            notch(width: 250) {
                VStack(spacing: 9) {
                    ForEach([("cpu", 0.24), ("memorychip", 0.61)], id: \.0) { symbol, share in
                        HStack(spacing: 9) {
                            Image(systemName: symbol).frame(width: 18 * panelScale)
                            bar(share)
                        }
                    }
                }
            }
        case .phone:
            notch(width: 230) {
                VStack(alignment: .leading, spacing: 9) {
                    row("iphone", Text(verbatim: "web-app"))
                    HStack(spacing: 8) {
                        ForEach([PermissionRequestDecision.allowOnceLabel, PermissionRequestDecision.denyLabel], id: \.self) { label in
                            Text(label).padding(.horizontal, 14).padding(.vertical, 5)
                                .background(Capsule().fill(Self.palette.slateDeep))
                        }
                    }
                }
            }
        case .quickTools:
            notch(width: 220) {
                HStack(spacing: 24) {
                    ForEach(["eyedropper", "text.viewfinder", "photo.on.rectangle"], id: \.self) { Image(systemName: $0).font(.system(size: 22 * panelScale)) }
                }
                .frame(maxWidth: .infinity)
            }
        default: EmptyView()
        }
    }

    private func row(_ symbol: String, _ text: Text, dim: Bool = false) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).frame(width: 18 * panelScale)
            text
        }
        .foregroundColor(dim ? Self.palette.inkSecondary : Self.palette.inkPrimary)
    }

    private func bar(_ share: Double) -> some View {
        Capsule().fill(Self.palette.slateDeep).frame(height: 5 * panelScale)
            .overlay { Capsule().fill(Self.palette.aliveInk).scaleEffect(x: share, anchor: .leading) }
            .clipShape(Capsule())
    }

    private func line(_ text: LocalizedStringKey, dim: Bool = false) -> Text {
        Text(text).foregroundColor(dim ? Self.palette.inkSecondary : Self.palette.inkPrimary)
    }

    private func notch(width: CGFloat, @ViewBuilder content: () -> some View) -> some View {
        content()
            .font(.system(size: 12 * panelScale, design: .rounded))
            .foregroundColor(Self.palette.inkPrimary)
            .padding(EdgeInsets(top: 32, leading: 18, bottom: 14, trailing: 18))
            .frame(width: width * panelScale, alignment: .leading)
            .background(UnevenRoundedRectangle(bottomLeadingRadius: 16, bottomTrailingRadius: 16, style: .continuous).fill(Color.black))
    }
}
