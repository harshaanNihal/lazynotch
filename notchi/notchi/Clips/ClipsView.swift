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
        Text("Screenshots you take show up here. Drag one into a terminal to give it to an agent.")
            .panelFont(size: 12)
            .foregroundColor(TerminalColors.secondaryText)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16 * panelScale)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
}

private struct ClipCell: View {
    private static let aspectRatio: CGFloat = 140 / 88

    let clip: Clip
    let now: Date
    let onRemove: () -> Void

    @State private var thumbnail: NSImage?
    @State private var isCopied = false
    @State private var copyResetTask: Task<Void, Never>?
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var relativeTime: String {
        ClipStore.relativeTime(from: clip.createdAt, to: now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3 * panelScale) {
            // The fixed-ratio well sets the cell's size; the thumbnail fills it from an overlay and is clipped,
            // so a wide screenshot can't push the cell past its column and over its neighbours.
            RoundedRectangle(cornerRadius: 8 * panelScale, style: .continuous)
                .fill(NightPalette.well)
                .aspectRatio(Self.aspectRatio, contentMode: .fit)
                .overlay {
                    if let thumbnail {
                        Image(nsImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image(systemName: "photo")
                            .panelIcon(size: 16, weight: .medium)
                            .foregroundColor(TerminalColors.dimmedText)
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
                .clipShape(RoundedRectangle(cornerRadius: 8 * panelScale, style: .continuous))

            HStack(spacing: 4 * panelScale) {
                Text(verbatim: clip.name)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.secondaryText)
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
        .onTapGesture(perform: copyFile)
        .help(String(localized: "Click to copy · drag into a terminal"))
        .onDrag {
            NSItemProvider(object: clip.url as NSURL)
        }
        .contextMenu {
            Button(String(localized: "Copy path"), action: copyPath)
            Button(String(localized: "Show in Finder"), action: showInFinder)
            Divider()
            Button(String(localized: "Remove from Clips"), action: onRemove)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(String(localized: "Screenshot, \(clip.name), \(relativeTime)"))
        .accessibilityAction(named: String(localized: "Copy"), copyFile)
        .task(id: clip.url) {
            let request = QLThumbnailGenerator.Request(
                fileAt: clip.url,
                size: CGSize(width: 140 * panelScale, height: 88 * panelScale),
                scale: 2,
                representationTypes: .thumbnail
            )
            let representation = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request)
            guard !Task.isCancelled else { return }
            thumbnail = representation?.nsImage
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
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.15)) {
            isCopied = true
        }
        copyResetTask = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.15)) {
                isCopied = false
            }
        }
    }

    private func showInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([clip.url])
    }
}
