import AppKit
import QuickLookThumbnailing
import SwiftUI

struct ClipsView: View {
    private let store = ClipStore.shared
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
                                ClipCell(clip: clip, now: context.date) {
                                    store.hide(clip)
                                }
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
        }
        .onDisappear {
            store.isPageVisible = false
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

private enum ThumbnailCache {
    static let images = NSCache<NSURL, NSImage>()
}

private struct ClipCell: View {
    private static let aspectRatio: CGFloat = 140 / 88

    let clip: Clip
    let now: Date
    let onRemove: () -> Void

    @State private var thumbnail: NSImage?
    @State private var isCopied = false
    @State private var isHovered = false
    @State private var copyResetTask: Task<Void, Never>?
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
        RelativeDateTimeFormatter().localizedString(for: clip.createdAt, relativeTo: now)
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
                // Rests under a ground veil so a white capture can't outshine the panel; hover lifts it.
                .overlay {
                    if thumbnail != nil {
                        NightPalette.ground.opacity(isHovered ? 0 : 0.12)
                            .animation(motion, value: isHovered)
                            .allowsHitTesting(false)
                    }
                }
                .overlay {
                    if isCopied {
                        ZStack {
                            NightPalette.ground.opacity(0.78)
                            Text("Copied")
                                .panelFont(size: 11, weight: .semibold)
                                .foregroundColor(NightPalette.glowInk)
                        }
                        .transition(.opacity)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: themedRadius(8 * panelScale), style: .continuous))

            HStack(spacing: 4 * panelScale) {
                Text(verbatim: caption)
                    .panelFont(size: 10)
                    .foregroundColor(isHovered ? TerminalColors.primaryText : TerminalColors.secondaryText)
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
        .onHover { isHovered = $0 }
        .onTapGesture(perform: copyFile)
        .focusable()
        .onKeyPress(.return) { copyFile(); return .handled }
        .onKeyPress(.space) { copyFile(); return .handled }
        .help(String(localized: "Click to copy · drag onto an agent or into a terminal") + "\n" + clip.name)
        .onDrag {
            NSItemProvider(object: clip.url as NSURL)
        }
        .contextMenu {
            Button(String(localized: "Copy path"), action: copyPath)
            Button(String(localized: "Show in Finder"), action: showInFinder)
            Divider()
            Button(String(localized: "Hide from Screens"), action: onRemove)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(String(localized: "Screenshot, \(caption), \(spokenAge)"))
        .accessibilityAction(named: String(localized: "Copy"), copyFile)
        .accessibilityAction(named: String(localized: "Copy path"), copyPath)
        .accessibilityAction(named: String(localized: "Show in Finder"), showInFinder)
        .accessibilityAction(named: String(localized: "Hide from Screens"), onRemove)
        .task(id: clip.url) {
            if let cached = ThumbnailCache.images.object(forKey: clip.url as NSURL) {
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
            ThumbnailCache.images.setObject(image, forKey: clip.url as NSURL)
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
