import SwiftUI

/// Pick a colour, copy text from the screen, browse wallpapers, and match the theme to the one that is set.
struct QuickToolsCard: View {
    private let picker = ScreenPicker.shared
    private let wallpapers = Wallpapers.shared
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        ToolFrame(title: "Quick tools", icon: "eyedropper", trailing: { EmptyView() }) {
            SegmentFlow(spacing: 14 * panelScale, expands: false) {
                PanelTextAction(title: "Pick a colour", icon: "eyedropper", size: .small) { picker.pickColour() }
                PanelTextAction(title: "Copy text from the screen", icon: "text.viewfinder", size: .small) { picker.readText() }
                    .disabled(picker.isReading)
            }
            if !picker.colours.isEmpty {
                HStack(spacing: 4 * panelScale) { ForEach(picker.colours, id: \.self) { swatch($0) } }
            }
            if let note = picker.note { ToolNote(Text(verbatim: note)) }
            wallpaper
        }
        .task(id: wallpapers.folder) { await wallpapers.load() }
    }

    private func swatch(_ hex: String) -> some View {
        Button { picker.copy(hex) } label: {
            RoundedRectangle(cornerRadius: themedRadius(6 * panelScale), style: .continuous)
                .fill(Color(hex: hex) ?? .clear)
                .overlay(RoundedRectangle(cornerRadius: themedRadius(6 * panelScale), style: .continuous).strokeBorder(NightPalette.ink.opacity(0.25), lineWidth: 1))
                .frame(width: 22 * panelScale, height: 22 * panelScale)
                .padding(1 * panelScale)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .help(hex)
        .accessibilityLabel(Text("Copy \(hex)"))
    }

    @ViewBuilder
    private var wallpaper: some View {
        HStack(spacing: 12 * panelScale) {
            Text("Wallpaper").panelFont(size: 12, weight: .semibold).foregroundColor(TerminalColors.primaryText).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if !wallpapers.before.isEmpty { PanelTextAction(title: "Undo", role: .quiet, size: .small) { wallpapers.undo() } }
            PanelTextAction(title: "Folder…", role: .quiet, size: .small, action: choose)
        }
        .padding(.top, 4 * panelScale)
        if wallpapers.pictures.isEmpty {
            ToolNote(Text("Choose a folder with pictures to browse it here."))
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 6 * panelScale) { ForEach(wallpapers.pictures, id: \.self) { picture($0) } }
            }
            .frame(height: 54 * panelScale)
        }
        SegmentFlow(spacing: 14 * panelScale, expands: false) {
            PanelTextAction(title: "Colour my theme from the wallpaper", icon: "paintpalette", size: .small) { Task { await wallpapers.matchTheme() } }
            if wallpapers.themeBefore != nil { PanelTextAction(title: "Undo", role: .quiet, size: .small, accessibilityLabel: String(localized: "Undo the theme's colours")) { wallpapers.undoTheme() } }
        }
        if let problem = wallpapers.problem { ToolNote(Text(verbatim: problem)) }
    }

    private func picture(_ url: URL) -> some View {
        let shape = RoundedRectangle(cornerRadius: themedRadius(8 * panelScale), style: .continuous)
        let name = url.deletingPathExtension().lastPathComponent, isSet = wallpapers.current == url
        return Button { wallpapers.set(url) } label: {
            Color.clear
                .frame(width: 84 * panelScale, height: 52 * panelScale)
                .overlay { if let image = wallpapers.thumbnails[url] { Image(nsImage: image).resizable().scaledToFill() } else { NightPalette.slateDeep } }
                .clipShape(shape)
                .overlay(shape.strokeBorder(isSet ? NightPalette.glowInk : NightPalette.ink.opacity(0.12), lineWidth: isSet ? 2 : 1))
                .contentShape(shape)
        }
        .buttonStyle(PressableButtonStyle())
        .help(name)
        .accessibilityLabel(Text("Set \(name) as the wallpaper"))
        .accessibilityAddTraits(isSet ? .isSelected : [])
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.directoryURL = wallpapers.folder
        panel.level = .mainMenu + 4
        NSApp.activate()
        if panel.runModal() == .OK, let folder = panel.url { wallpapers.folder = folder }
    }
}
