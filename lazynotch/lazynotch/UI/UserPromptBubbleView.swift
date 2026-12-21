import AppKit
import ImageIO
import SwiftUI

/// The user's own message: a filled bubble on the right, so it never reads as something the agent said.
struct UserPromptBubbleView: View {
    let text: String?
    let hasOtherAttachments: Bool
    let imageAttachments: [UserPromptImageAttachment]

    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded = false
    @State private var collapsedTextWidth: CGFloat?
    @State private var availableWidth: CGFloat = 0
    @State private var renderedTextWidth: CGFloat = 0
    @State private var hoveredLink: URL?
    @State private var cache = PromptBubbleCache()
    @State private var previewedImage: UserPromptImageAttachment?
    @State private var previewAnchor: CGPoint = .zero

    private static let collapsedLineLimit = 5
    private static let fontSize: CGFloat = 13
    private static let horizontalPadding: CGFloat = 12
    /// What the bubble always leaves free on its left, so a long one still sits on the user's side.
    private static let leadingRoom: CGFloat = 40
    private static let chevronRoom: CGFloat = 16
    private static let previewPadding: CGFloat = 8

    var body: some View {
        let prompt = promptAttributed
        let displayedPrompt = prompt.map { isExpanded ? $0 : collapsedPrompt($0) }
        let isTruncated = prompt.map { collapsedPrompt($0) != $0 } ?? false
        let renderedPrompt = displayedPrompt.map(promptText)
        let showsChevron = isExpanded || isTruncated
        let ink = ThemeStore.shared.resolved.palette.promptBubbleInk

        return VStack(alignment: .leading, spacing: renderedPrompt == nil ? 0 : 10 * panelScale) {
            imagePreviews

            if let renderedPrompt {
                renderedPrompt
                    .lineLimit(isExpanded ? nil : Self.collapsedLineLimit)
                    .truncationMode(.tail)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
                    } action: { width in
                        if !isExpanded { collapsedTextWidth = width }
                    }
                    .frame(width: isExpanded ? collapsedTextWidth : nil, alignment: .leading)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
                    } action: { width in
                        renderedTextWidth = width
                    }
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            cache.hoverLocation = location
                            let linkUnderPointer = displayedPrompt.flatMap { link(at: location, in: $0) }
                            if linkUnderPointer != hoveredLink { hoveredLink = linkUnderPointer }
                        case .ended:
                            hoveredLink = nil
                        }
                    }
                    .pointerStyle(hoveredLink == nil ? nil : .link)
                    // The popover is only a glance at the image, so it goes once the pointer leaves the link.
                    .onChange(of: hoveredLink) { _, link in
                        if let previewedImage, link?.path != previewedImage.path { self.previewedImage = nil }
                    }
                    .environment(\.openURL, OpenURLAction { url in
                        guard FileChipText.isImageFileLink(url) else { return .systemAction }
                        previewAnchor = cache.hoverLocation
                        previewedImage = UserPromptImageAttachment(displayName: url.lastPathComponent, path: url.path)
                        return .handled
                    })
                    .popover(
                        item: $previewedImage,
                        attachmentAnchor: .rect(.rect(CGRect(origin: previewAnchor, size: .zero)))
                    ) { attachment in
                        UserPromptImagePreview(attachment: attachment, presentation: .single)
                            .padding(Self.previewPadding)
                    }
            }
        }
        .panelFont(size: Self.fontSize)
        .foregroundColor(ink)
        .tint(ink)
        .padding(.horizontal, Self.horizontalPadding)
        .padding(.trailing, showsChevron ? Self.chevronRoom : 0)
        .padding(.vertical, 7 * panelScale)
        // Sits in the room the collapse width leaves free on the right.
        .overlay(alignment: .topTrailing) {
            if showsChevron {
                Image(systemName: "chevron.right")
                    .panelIcon(size: 11, weight: .semibold)
                    .foregroundColor(ink)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .padding(.top, 9 * panelScale)
                    .padding(.trailing, 9)
                    .accessibilityHidden(true)
            }
        }
        .background(
            ThemeStore.shared.resolved.palette.promptBubbleFill,
            in: RoundedRectangle(cornerRadius: themedRadius(12 * panelScale), style: .continuous)
        )
        // lineLimit isn't animatable: the text jumps to full height while the frame animates,
        // so clip to the animating frame to keep the overflow from painting outside the row.
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture(perform: toggleExpansion)
        .focusable()
        .onKeyPress(keys: [.space, .return]) { _ in
            toggleExpansion()
            return .handled
        }
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isExpanded ? String(localized: "Expanded") : String(localized: "Collapsed"))
        .accessibilityAction(named: isExpanded ? String(localized: "Collapse") : String(localized: "Expand"), toggleExpansion)
        .padding(.leading, Self.leadingRoom)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            availableWidth = width
        }
    }

    private func toggleExpansion() {
        withAnimation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)) {
            isExpanded.toggle()
        }
    }

    @ViewBuilder
    private var imagePreviews: some View {
        if imageAttachments.count == 1, let attachment = imageAttachments.first {
            UserPromptImagePreview(attachment: attachment, presentation: .single)
        } else if imageAttachments.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 8 * panelScale) {
                    ForEach(imageAttachments, id: \.path) { attachment in
                        UserPromptImagePreview(attachment: attachment, presentation: .gallery)
                    }
                }
            }
            .frame(width: 300 * panelScale, height: 112 * panelScale)
        }
    }

    private var fontScale: CGFloat {
        PanelTypography.fontScale(panelScale: panelScale)
    }

    private func promptText(_ attributed: AttributedString) -> Text {
        FileChipText.render(
            attributed: attributed,
            surface: .bubble,
            baseColor: ThemeStore.shared.resolved.palette.promptBubbleInk,
            fontSize: Self.fontSize,
            fontScale: fontScale,
            hoveredLink: hoveredLink
        )
    }

    private func link(at location: CGPoint, in attributed: AttributedString) -> URL? {
        FileChipText.link(
            at: location,
            in: attributed,
            width: renderedTextWidth,
            fontSize: Self.fontSize,
            fontScale: fontScale
        )
    }

    private var promptAttributed: AttributedString? {
        let body = text.map { text in
            FileChipText.displayAttributed(cache.parsedPrompt(for: text) { FileChipText.inlineAttributed(text) })
        }
        guard hasOtherAttachments else { return body }

        var label = AttributedString(String(localized: "Attached file"))
        label.inlinePresentationIntent = .stronglyEmphasized
        guard let body else { return label }
        return label + AttributedString("\n") + body
    }

    private func collapsedPrompt(_ attributed: AttributedString) -> AttributedString {
        let textWidth = availableWidth - Self.leadingRoom - 2 * Self.horizontalPadding - Self.chevronRoom
        let typography = ThemeStore.shared.resolved.typography
        let key = PromptBubbleCache.CollapsedKey(prompt: attributed, width: textWidth, fontScale: fontScale, typography: typography)
        return cache.collapsedPrompt(for: key) {
            let collapsed = PromptTailTruncation.collapsed(
                attributed,
                width: textWidth,
                lineLimit: Self.collapsedLineLimit
            ) { candidate in
                FileChipText.measurementAttributedString(from: candidate, fontSize: Self.fontSize, fontScale: fontScale, typography: typography)
            }
            return collapsed ?? attributed
        }
    }
}

/// Holds what the bubble reuses between renders. Writes here don't invalidate the view the way
/// @State writes do, so the pointer can be tracked on every mouse move without re-running `body`.
final class PromptBubbleCache {
    // The prompt carries its image size labels, so a resized image still re-collapses.
    struct CollapsedKey: Equatable {
        let prompt: AttributedString
        let width: CGFloat
        let fontScale: CGFloat
        let typography: ThemeTypography
    }

    // Only read when an image link is clicked, to anchor its popover.
    var hoverLocation: CGPoint = .zero
    private var collapsed: (key: CollapsedKey, prompt: AttributedString)?
    private var parsed: (text: String, prompt: AttributedString)?

    // The isolated-deinit back-deploy shim aborts on macOS 15; this deinit only releases stored properties.
    nonisolated deinit {}

    /// The markdown parse alone; image size labels are still read fresh on every display.
    func parsedPrompt(for text: String, compute: () -> AttributedString) -> AttributedString {
        if let parsed, parsed.text == text { return parsed.prompt }
        let prompt = compute()
        parsed = (text, prompt)
        return prompt
    }

    func collapsedPrompt(for key: CollapsedKey, compute: () -> AttributedString) -> AttributedString {
        if let collapsed, collapsed.key == key { return collapsed.prompt }
        let prompt = compute()
        collapsed = (key, prompt)
        return prompt
    }
}

private struct UserPromptImagePreview: View {
    enum Presentation {
        case single
        case gallery
    }

    let attachment: UserPromptImageAttachment
    let presentation: Presentation

    @Environment(\.panelScale) private var panelScale
    @State private var thumbnail: NSImage?
    @State private var didFinishLoading = false

    var body: some View {
        framed(content)
            .background(NightPalette.well.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: themedRadius(10 * panelScale), style: .continuous))
            .accessibilityLabel(attachment.displayName)
            .task(id: attachment.path) {
                thumbnail = nil
                didFinishLoading = false
                let loaded = await UserPromptImageThumbnailLoader.thumbnail(for: attachment.path)
                guard !Task.isCancelled else { return }
                thumbnail = loaded
                didFinishLoading = true
            }
    }

    @ViewBuilder
    private var content: some View {
        if let thumbnail {
            Image(nsImage: thumbnail)
                .resizable()
                .scaledToFit()
        } else if didFinishLoading {
            Text("Attached file").bold()
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private func framed(_ view: some View) -> some View {
        switch presentation {
        case .single where thumbnail != nil:
            view.frame(maxWidth: 300 * panelScale, maxHeight: 180 * panelScale)
        case .single, .gallery:
            view.frame(width: 146 * panelScale, height: 112 * panelScale)
        }
    }
}

private enum UserPromptImageThumbnailLoader {
    private nonisolated static let maxPixelSize = 600
    private nonisolated(unsafe) static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.totalCostLimit = 48 * 1024 * 1024
        return cache
    }()

    static func thumbnail(for path: String) async -> NSImage? {
        await Task.detached(priority: .userInitiated) { load(path) }.value
    }

    private nonisolated static func load(_ path: String) -> NSImage? {
        guard let cacheKey = cacheKey(for: path) else { return nil }
        if let cached = cache.object(forKey: cacheKey) {
            return cached
        }
        guard let decoded = decodeThumbnail(at: path) else { return nil }

        let image = NSImage(cgImage: decoded, size: NSSize(width: decoded.width, height: decoded.height))
        cache.setObject(image, forKey: cacheKey, cost: decoded.bytesPerRow * decoded.height)
        return image
    }

    private nonisolated static func cacheKey(for path: String) -> NSString? {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: path) else { return nil }
        let modified = (attributes[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let size = (attributes[.size] as? NSNumber)?.int64Value ?? 0
        return "\(path)|\(modified)|\(size)" as NSString
    }

    private nonisolated static func decodeThumbnail(at path: String) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil) else {
            return nil
        }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

extension UserPromptImageAttachment: Identifiable {
    var id: String { path }
}
