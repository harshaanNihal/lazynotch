import AppKit
import QuickLookThumbnailing
import SwiftUI

struct ClipsView: View {
    private let store = ClipStore.shared
    private let quickLook = ClipQuickLookController.shared
    @FocusState private var focusedClipURL: URL?
    @Environment(\.panelScale) private var panelScale

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8 * panelScale), count: 3)
    }

    var body: some View {
        Group {
            if store.clips.isEmpty {
                emptyState
            } else {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    ScrollView(showsIndicators: false) {
                        LazyVGrid(columns: columns, spacing: 8 * panelScale) {
                            ForEach(store.clips) { clip in
                                ClipCell(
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

    private var emptyState: some View {
        Text("Screenshots you take show up here. Drag one onto an agent on the Fleet tab, or into a terminal, to give it to that agent.")
            .panelFont(size: 12)
            .foregroundColor(TerminalColors.secondaryText)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16 * panelScale)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

enum ClipThumbnailCache {
    static let images = NSCache<NSURL, NSImage>()
}

private struct ClipCell: View {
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

    /// macOS names captures by date and time, which tells twelve of them apart no better than the age does.
    // ponytail: a name holding an ISO date counts as the default; renamed files show their name.
    private var caption: String {
        guard clip.name.range(of: #"\d{4}-\d{2}-\d{2}"#, options: .regularExpression) != nil else { return clip.name }
        return clip.createdAt.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }

    private var spokenAge: String {
        ClipCell.ageFormatter.localizedString(for: clip.createdAt, relativeTo: now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3 * panelScale) {
            // The fixed-ratio well sets the cell's size; the thumbnail fills it from an overlay and is clipped,
            // so a wide screenshot can't push the cell past its column and over its neighbours.
            RoundedRectangle(cornerRadius: themedRadius(8 * panelScale), style: .continuous)
                .fill(NightPalette.well)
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
                        RoundedRectangle(cornerRadius: themedRadius(8 * panelScale), style: .continuous)
                            .strokeBorder(TerminalColors.secondaryText, lineWidth: 1.5)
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
                .clipShape(RoundedRectangle(cornerRadius: themedRadius(8 * panelScale), style: .continuous))
                .background {
                    ClipFrameAnchor(url: clip.url, controller: quickLook)
                }

            HStack(spacing: 4 * panelScale) {
                Text(verbatim: caption)
                    .panelFont(size: 10)
                    .monospacedDigit()
                    .foregroundColor(isActive ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 0)

                Text(verbatim: relativeTime)
                    .panelFont(size: 10)
                    .monospacedDigit()
                    .foregroundColor(TerminalColors.dimmedText)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
            onHoverChanged(hovering)
        }
        .onDisappear {
            if isHovered {
                isHovered = false
                onHoverChanged(false)
            }
        }
        .onTapGesture(perform: copyFile)
        .focusable()
        .onKeyPress(.return) { copyFile(); return .handled }
        .onKeyPress(.space) { onQuickLook(); return .handled }
        .help(String(localized: "Click to copy · drag onto an agent or into a terminal") + "\n" + clip.name)
        .onDrag {
            NSItemProvider(object: clip.url as NSURL)
        }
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
                size: CGSize(width: 160 * panelScale, height: 100 * panelScale),
                scale: NSScreen.main?.backingScaleFactor ?? 2,
                representationTypes: .thumbnail
            )
            let representation = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request)
            guard !Task.isCancelled, let image = representation?.nsImage else { return }
            ClipThumbnailCache.images.setObject(image, forKey: clip.url as NSURL)
            withAnimation(motion) { thumbnail = image }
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
