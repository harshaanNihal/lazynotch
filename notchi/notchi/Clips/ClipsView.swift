import AppKit
import QuickLookThumbnailing
import SwiftUI

struct ClipsView: View {
    private let store = ClipStore.shared
    private let quickLook = ClipQuickLookController.shared
    @FocusState private var focusedClipURL: URL?
    @Environment(\.panelScale) private var panelScale

    /// "3 screens today", else what is true instead, so the page always says its state.
    static func headline(total: Int, today: Int) -> String {
        // Inflection ("1 screen", "3 screens") only works through an AttributedString.
        if today > 0 { return String(AttributedString(localized: "^[\(today) screen](inflect: true) today").characters) }
        return total > 0 ? String(localized: "No screens today") : String(localized: "No screens yet")
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            VStack(alignment: .leading, spacing: 10 * panelScale) {
                masthead(now: context.date)
                if store.clips.isEmpty {
                    emptyState
                } else {
                    ScrollView(showsIndicators: false) {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(store.clips) { clip in
                                ClipRow(
                                    clip: clip,
                                    now: context.date,
                                    isFocused: focusedClipURL == clip.url,
                                    quickLook: quickLook,
                                    onHoverChanged: { isHovered in
                                        quickLook.setHoveredClip(clip.url, isHovered: isHovered)
                                    },
                                    onQuickLook: {
                                        quickLook.toggle(for: clip.url, clips: store.clips)
                                    },
                                    onRemove: {
                                        store.hide(clip)
                                    }
                                )
                                .focused($focusedClipURL, equals: clip.url)
                                if clip.id != store.clips.last?.id { PanelHairline() }
                            }
                        }
                        .padding(.bottom, 4 * panelScale)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            store.isPageVisible = true
            store.markSeen()
            quickLook.syncClips(store.clips)
        }
        .onDisappear {
            store.isPageVisible = false
            quickLook.clearTargets()
        }
        .onChange(of: store.clips) { _, clips in
            quickLook.syncClips(clips)
        }
        .onChange(of: focusedClipURL) { _, url in
            quickLook.setFocusedClip(url)
        }
    }

    private func masthead(now: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Screenshots").panelKicker()
            PanelHeadline(Self.headline(total: store.clips.count, today: ClipStore.todayCount(store.clips, now: now)))
        }
        .padding(.horizontal, 6)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            Text("Take one with ⇧⌘4 and it shows up here.")
                .foregroundColor(TerminalColors.primaryText)
            Text("Then drag it onto an agent on the Fleet tab, or into a terminal, to hand it over.")
                .foregroundColor(TerminalColors.secondaryText)
        }
        .panelFont(size: 12)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 6)
    }
}

/// A 1pt line in Dusk Slate: the page's only divider.
struct PanelHairline: View {
    var body: some View {
        Rectangle().fill(NightPalette.slateDeep.opacity(0.5)).frame(height: 1)
    }
}

enum ClipThumbnailCache {
    static let images = NSCache<NSURL, NSImage>()
}

private struct ClipRow: View {
    private static let aspectRatio: CGFloat = 140 / 88
    private static let ageFormatter = RelativeDateTimeFormatter()

    let clip: Clip
    let now: Date
    let isFocused: Bool
    let quickLook: ClipQuickLookController
    let onHoverChanged: (Bool) -> Void
    let onQuickLook: () -> Void
    let onRemove: () -> Void

    @State private var thumbnail: NSImage?
    @State private var isCopied = false
    @State private var isHovered = false
    @State private var targets: [FlockMember] = []
    @State private var copyResetTask: Task<Void, Never>?
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isActive: Bool { isHovered || isFocused }

    private var relativeTime: String {
        ClipStore.relativeTime(from: clip.createdAt, to: now)
    }

    private var motion: Animation? {
        Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
    }

    /// The moment it was taken; macOS names captures by date and time, which tells twelve of them apart no better.
    private var caption: String {
        clip.createdAt.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }

    private var spokenAge: String {
        ClipRow.ageFormatter.localizedString(for: clip.createdAt, relativeTo: now)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14 * panelScale) {
            preview
                .frame(width: 164 * panelScale)

            VStack(alignment: .leading, spacing: 6 * panelScale) {
                Text(verbatim: "\(caption) · \(relativeTime)")
                    .panelKicker()
                    .monospacedDigit()
                    .lineLimit(1)
                Text(verbatim: clip.name)
                    .panelMachineText()
                    .foregroundColor(isActive ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(2)
                    .truncationMode(.middle)
                HStack(spacing: 12 * panelScale) {
                    if !targets.isEmpty {
                        Menu {
                            ForEach(targets) { member in
                                Button(member.title) { _ = ScreenHandoff.give(clip.url, to: member) }
                            }
                        } label: {
                            ClipActionLabel(title: "Send to agent")
                        }
                        .menuStyle(.button)
                        .buttonStyle(.plain)
                        .menuIndicator(.hidden)
                        .fixedSize()
                    }
                    ClipTextAction(title: "Copy", action: copyFile)
                }
                .padding(.top, 2 * panelScale)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8 * panelScale)
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
            if hovering { targets = ScreenHandoff.liveTargets() }
            onHoverChanged(hovering)
        }
        .onAppear { targets = ScreenHandoff.liveTargets() }
        .onDisappear {
            if isHovered {
                isHovered = false
                onHoverChanged(false)
            }
        }
        .focusable()
        .onKeyPress(.return) { copyFile(); return .handled }
        .onKeyPress(.space) { onQuickLook(); return .handled }
        .contextMenu {
            let targets = ScreenHandoff.liveTargets()
            if !targets.isEmpty {
                Menu(String(localized: "Send to agent")) {
                    ForEach(targets) { member in
                        Button(member.title) { _ = ScreenHandoff.give(clip.url, to: member) }
                    }
                }
            }
            Button(String(localized: "Copy path"), action: copyPath)
            Button(String(localized: "Show in Finder"), action: showInFinder)
            Divider()
            Button(String(localized: "Hide from Screens"), action: onRemove)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(String(localized: "Screenshot, \(caption), \(spokenAge)"))
        .accessibilityAction(named: String(localized: "Quick Look"), onQuickLook)
        .accessibilityAction(named: String(localized: "Copy"), copyFile)
        .accessibilityAction(named: String(localized: "Copy path"), copyPath)
        .accessibilityAction(named: String(localized: "Show in Finder"), showInFinder)
        .accessibilityAction(named: String(localized: "Hide from Screens"), onRemove)
        .accessibilityActions {
            ForEach(ScreenHandoff.liveTargets()) { member in
                Button(String(localized: "Send to \(member.title)")) { _ = ScreenHandoff.give(clip.url, to: member) }
            }
        }
        .task(id: clip.url) {
            if let cached = ClipThumbnailCache.images.object(forKey: clip.url as NSURL) {
                thumbnail = cached
                return
            }
            let request = QLThumbnailGenerator.Request(
                fileAt: clip.url,
                size: CGSize(width: 240 * panelScale, height: 150 * panelScale),
                scale: NSScreen.main?.backingScaleFactor ?? 2,
                representationTypes: .thumbnail
            )
            let representation = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request)
            guard !Task.isCancelled, let image = representation?.nsImage else { return }
            ClipThumbnailCache.images.setObject(image, forKey: clip.url as NSURL)
            withAnimation(motion) { thumbnail = image }
        }
    }

    /// The screenshot itself, on the page's ground. The fixed ratio sets its size; the picture fills it from an overlay
    /// and is clipped, so a wide capture can't push past its column. Click copies; dragging hands it over.
    private var preview: some View {
        let shape = RoundedRectangle(cornerRadius: themedRadius(6 * panelScale), style: .continuous)
        return Color.clear
            .aspectRatio(Self.aspectRatio, contentMode: .fit)
            .overlay {
                if let thumbnail {
                    Image(nsImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                } else {
                    Image(systemName: "photo")
                        .panelIcon(size: 16, weight: .medium)
                        .foregroundColor(TerminalColors.dimmedText)
                }
            }
            // On dark themes, rest under a ground veil so a white capture can't outshine the panel; hover lifts it.
            .overlay {
                if thumbnail != nil, ThemeStore.shared.resolved.colorScheme != .light {
                    NightPalette.ground.opacity(isActive ? 0 : 0.12)
                        .animation(motion, value: isActive)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                if isFocused {
                    shape.strokeBorder(TerminalColors.secondaryText, lineWidth: 1.5)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                if isCopied {
                    ZStack {
                        NightPalette.ground.opacity(0.9)
                        Text("Copied")
                            .panelFont(size: 11, weight: .semibold)
                            .foregroundColor(NightPalette.glowInk)
                    }
                    .transition(.opacity)
                }
            }
            .clipShape(shape)
            .background {
                ClipFrameAnchor(url: clip.url, controller: quickLook)
            }
            .contentShape(shape)
            .onTapGesture(perform: copyFile)
            .help(String(localized: "Click to copy · drag onto an agent or into a terminal") + "\n" + clip.name)
            .onDrag {
                NSItemProvider(object: clip.url as NSURL)
            }
    }

    private func copyFile() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([clip.url as NSURL])
        showCopiedFeedback()
    }

    private func copyPath() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(clip.url.path, forType: .string)
        showCopiedFeedback()
    }

    private func showCopiedFeedback() {
        copyResetTask?.cancel()
        withAnimation(motion) {
            isCopied = true
        }
        copyResetTask = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            withAnimation(motion) {
                isCopied = false
            }
        }
    }

    private func showInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([clip.url])
    }
}

/// A calm text action: no pill, underlined on hover.
private struct ClipTextAction: View {
    let title: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) { ClipActionLabel(title: title) }
            .buttonStyle(.plain)
    }
}

private struct ClipActionLabel: View {
    let title: LocalizedStringKey
    @State private var isOver = false

    var body: some View {
        Text(title)
            .panelFont(size: 11, weight: .semibold)
            .lineLimit(1)
            .fixedSize()
            .underline(isOver)
            .foregroundColor(isOver ? TerminalColors.primaryText : TerminalColors.secondaryText)
            .widenHitArea(h: 2, v: 4)
            .onHover { isOver = $0 }
    }
}

private struct ClipFrameAnchor: NSViewRepresentable {
    let url: URL
    let controller: ClipQuickLookController

    func makeNSView(context: Context) -> AnchorView {
        let view = AnchorView()
        view.bind(url: url, controller: controller)
        return view
    }

    func updateNSView(_ nsView: AnchorView, context: Context) {
        nsView.bind(url: url, controller: controller)
    }

    final class AnchorView: NSView {
        private var registeredURL: URL?
        private weak var controller: ClipQuickLookController?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        func bind(url: URL, controller: ClipQuickLookController) {
            if let registeredURL, registeredURL != url {
                self.controller?.unregisterFrameView(self, for: registeredURL)
            }
            registeredURL = url
            self.controller = controller
            controller.registerFrameView(self, for: url)
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let registeredURL else { return }
            if window == nil {
                controller?.unregisterFrameView(self, for: registeredURL)
            } else {
                controller?.registerFrameView(self, for: registeredURL)
            }
        }
    }
}
