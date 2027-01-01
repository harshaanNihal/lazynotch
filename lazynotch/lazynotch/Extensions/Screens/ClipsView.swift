import AppKit
import QuickLookThumbnailing
import SwiftUI

struct ClipsView: View {
    private let store = ClipStore.shared
    private let quickLook = ClipQuickLookController.shared
    @FocusState private var focusedClipURL: URL?
    @State private var targets: [FlockMember] = []
    @AppStorage(AppSettings.clipsLayoutKey) private var layoutRaw = ClipsLayout.list.rawValue
    @AppStorage(ClipsView.usedKey) private var hasUsedClips = false
    @Environment(\.panelScale) private var panelScale
    @Environment(\.cardPage) private var cardPage
    @State private var lastHidden: Clip?
    @State private var undoTask: Task<Void, Never>?

    private func offerUndo(for clip: Clip) {
        lastHidden = clip
        undoTask?.cancel()
        undoTask = Task {
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            lastHidden = nil
        }
    }

    /// Set by the first copy or drag, after which the page stops explaining them.
    fileprivate static let usedKey = "clipsHasCopiedOrDragged"

    private var layout: ClipsLayout {
        #if DEBUG
        // `NOTCHDECK_CLIPS_LAYOUT=grid` forces a layout for captures without touching defaults.
        if let forced = ProcessInfo.processInfo.environment["NOTCHDECK_CLIPS_LAYOUT"].flatMap(ClipsLayout.init(rawValue:)) { return forced }
        #endif
        return ClipsLayout(rawValue: layoutRaw) ?? .list
    }

    /// "3 screens today", else what is true instead, so the page always says its state.
    static func headline(total: Int, today: Int, problem: ClipStore.FolderProblem? = nil) -> String {
        switch problem {
        case .unreadable: return String(localized: "Can't read your screenshots")
        case .missing: return String(localized: "Screenshot folder not found")
        case nil: break
        }
        // Inflection ("1 screen", "3 screens") only works through an AttributedString.
        if today > 0 { return String(AttributedString(localized: "^[\(today) screen](inflect: true) today").characters) }
        return total > 0 ? String(localized: "No screens today") : String(localized: "No screens yet")
    }

    private var classic: some View {
        VStack(alignment: .leading, spacing: 10 * panelScale) {
            masthead
            if store.clips.isEmpty {
                emptyState
            } else {
                if !hasUsedClips { hint }
                ScrollView(showsIndicators: false) {
                    Group {
                        if layout == .grid {
                            LazyVGrid(
                                columns: Array(repeating: GridItem(.flexible(), spacing: 12 * panelScale, alignment: .top), count: 3),
                                alignment: .leading,
                                spacing: 12 * panelScale
                            ) { clipRows }
                        } else {
                            LazyVStack(alignment: .leading, spacing: 0) { clipRows }
                        }
                    }
                    // Clears the fade below, so the last row can be scrolled out of it.
                    .padding(.bottom, 16 * panelScale)
                }
                // The last row dissolves at the scroll edge instead of being sliced flat.
                .mask(
                    VStack(spacing: 0) {
                        Color.black
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: 16 * panelScale)
                    }
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    /// The latest capture large on the main card; the earlier ones small beside it.
    private var cards: some View {
        CardSplit(hasSide: store.clips.count > 1) {
            VStack(alignment: .leading, spacing: 10 * panelScale) {
                masthead
                if store.clips.isEmpty {
                    emptyState
                } else {
                    clipTiles(Array(store.clips.prefix(1)), card: .hero)
                    if !hasUsedClips { hint }
                }
            }
        } side: {
            VStack(alignment: .leading, spacing: 9 * panelScale) {
                Text("Earlier")
                    .panelFont(size: 13, weight: .semibold)
                    .foregroundColor(TerminalColors.primaryText)
                    .accessibilityAddTraits(.isHeader)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 58 * panelScale), spacing: 8 * panelScale)], spacing: 8 * panelScale) {
                    clipTiles(Array(store.clips.dropFirst()), card: .thumb)
                }
            }
        }
    }

    private var hint: some View {
        Text("Click to copy · drag onto an agent or into a terminal")
            .panelFont(size: 10)
            .foregroundColor(TerminalColors.secondaryText)
    }

    var body: some View {
        Group {
            if cardPage == nil { classic } else { cards }
        }
        .onAppear {
            store.restartIfFolderChanged()
            store.isPageVisible = true
            store.markSeen()
            quickLook.syncClips(store.clips)
            targets = ScreenHandoff.liveTargets()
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
            if url != nil { targets = ScreenHandoff.liveTargets() }
        }
        .onChange(of: SessionStore.shared.stableSessions.map(\.id)) {
            targets = ScreenHandoff.liveTargets()
        }
    }

    /// Today's captures run straight on from the headline; each earlier day gets its own kicker.
    private var clipRows: some View {
        ForEach(Self.days(of: store.clips), id: \.day) { group in
            Section {
                clipTiles(group.clips)
            } header: {
                if !Calendar.current.isDateInToday(group.day) {
                    Text(verbatim: group.day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))
                        .panelKicker()
                        .foregroundColor(TerminalColors.secondaryText)
                        .lineLimit(1)
                    .padding(.top, 4 * panelScale)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    /// Newest first, split where the calendar day changes.
    static func days(of clips: [Clip]) -> [(day: Date, clips: [Clip])] {
        var groups: [(day: Date, clips: [Clip])] = []
        for clip in clips {
            let day = Calendar.current.startOfDay(for: clip.createdAt)
            if groups.last?.day == day { groups[groups.count - 1].clips.append(clip) } else { groups.append((day, [clip])) }
        }
        return groups
    }

    private func clipTiles(_ clips: [Clip], card: ClipRow.Card? = nil) -> some View {
        ForEach(clips) { clip in
            ClipRow(
                clip: clip,
                layout: card == nil ? layout : .list,
                card: card,
                targets: targets,
                isFocused: focusedClipURL == clip.url,
                quickLook: quickLook,
                onHoverChanged: { isHovered in
                    quickLook.setHoveredClip(clip.url, isHovered: isHovered)
                    if isHovered { targets = ScreenHandoff.liveTargets() }
                },
                onQuickLook: {
                    quickLook.toggle(for: clip.url, clips: store.clips)
                },
                onRemove: {
                    store.hide(clip)
                    offerUndo(for: clip)
                }
            )
            .focused($focusedClipURL, equals: clip.url)
        }
    }

    /// The headline names the page's state; the layout switch sits right of it. Only the minute tick re-renders the headline.
    private var masthead: some View {
        HStack(alignment: .lastTextBaseline) {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                let title = Self.headline(total: store.clips.count, today: ClipStore.todayCount(store.clips, now: context.date), problem: store.folderProblem)
                if cardPage == nil {
                    PanelHeadline(title)
                } else {
                    Text(title).cardHeadline()
                }
            }
            Spacer(minLength: 0)
            if let clip = lastHidden {
                PanelTextAction(title: "Undo", role: .quiet, size: .small) {
                    store.unhide(clip)
                    lastHidden = nil
                    undoTask?.cancel()
                }
                .padding(.trailing, 8 * panelScale)
            }
            // On cards the arrangement is fixed, so there is no layout to switch.
            if cardPage == nil, !store.clips.isEmpty {
                QuietTabs(
                    items: [
                        QuietTabItem(id: ClipsLayout.grid, title: String(localized: "Grid")),
                        QuietTabItem(id: ClipsLayout.list, title: String(localized: "List")),
                    ],
                    selection: Binding(get: { layout }, set: { layoutRaw = $0.rawValue }),
                    size: .compact
                )
                .fixedSize()
            }
        }
    }

    /// Privacy & Security › Files & Folders, the same deep link Music and Day use.
    static let filesAndFoldersSettingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders")

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            if let problem = store.folderProblem, let folder = store.watchedFolder {
                Text(problem == .missing
                    ? String(localized: "The screenshot folder \(folder.lastPathComponent) doesn't exist.")
                    : String(localized: "lazyNotch can't read the screenshot folder \(folder.lastPathComponent)."))
                    .foregroundColor(TerminalColors.primaryText)
                Text(problem == .missing
                    ? String(localized: "Pick another folder in the Screenshot app's Options, or create this one.")
                    : String(localized: "Allow access in System Settings › Privacy & Security › Files & Folders."))
                    .foregroundColor(TerminalColors.secondaryText)
                if problem == .unreadable, let url = Self.filesAndFoldersSettingsURL {
                    PanelTextAction(title: "Open System Settings") { NSWorkspace.shared.open(url) }
                }
            } else {
                Text("Take one with ⇧⌘4 and it shows up here.")
                    .foregroundColor(TerminalColors.primaryText)
                Text("Then drag it onto an agent on the Fleet tab, or into a terminal, to hand it over.")
                    .foregroundColor(TerminalColors.secondaryText)
            }
        }
        .panelFont(size: 12)
        .fixedSize(horizontal: false, vertical: true)
    }
}

enum ClipThumbnailCache {
    static let images = NSCache<NSURL, NSImage>()
    /// Mean luminance per capture, worked out once when its thumbnail arrives.
    static let luminance = NSCache<NSURL, NSNumber>()

    /// Below this a capture is dark enough that the ground veil would blend it into the panel.
    static let darkThreshold = 0.2

    /// Mean Rec. 709 luminance, 0...1, from the image shrunk to 8 by 8.
    static func meanLuminance(of image: NSImage) -> Double {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return 1 }
        let side = 8
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drew = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drew else { return 1 }
        var total = 0.0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            total += 0.2126 * Double(pixels[index]) + 0.7152 * Double(pixels[index + 1]) + 0.0722 * Double(pixels[index + 2])
        }
        return total / Double(side * side) / 255
    }
}

private struct ClipRow: View {
    /// The row's two shapes on cards.
    enum Card { case hero, thumb }

    private static let listAspectRatio: CGFloat = 140 / 88
    private static let gridAspectRatio: CGFloat = 16 / 10
    /// Close to a screen's own shape where the height allows it; flatter at the others, so what is under it stays in view.
    private static var heroAspectRatio: CGFloat {
        switch ThemeStore.shared.resolved.size {
        case .normal: 16 / 7.6
        case .expanded: 16 / 10
        case .large: 16 / 7
        }
    }
    private static let ageFormatter = RelativeDateTimeFormatter()

    let clip: Clip
    let layout: ClipsLayout
    var card: Card? = nil
    /// Handed down once by the page, so a row never builds the creature roster itself.
    let targets: [FlockMember]
    let isFocused: Bool
    let quickLook: ClipQuickLookController
    let onHoverChanged: (Bool) -> Void
    let onQuickLook: () -> Void
    let onRemove: () -> Void

    @AppStorage(ClipsView.usedKey) private var hasUsedClips = false
    @State private var thumbnail: NSImage?
    @State private var isCopied = false
    @State private var feedback = ""
    @State private var isDark = false
    @State private var isHovered = false
    @State private var copyResetTask: Task<Void, Never>?
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isActive: Bool { isHovered || isFocused }

    private var motion: Animation? {
        Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion)
    }

    /// The moment it was taken; macOS names captures by date and time, which tells twelve of them apart no better.
    private var caption: String {
        clip.createdAt.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }

    private var time: String { clip.createdAt.formatted(.dateTime.hour().minute()) }

    /// The age ticks once a minute inside this line alone, so the rest of the row stays still.
    private var kicker: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let age = ClipStore.relativeTime(from: clip.createdAt, to: context.date)
            // The day is already the section's header (or "today" in the headline), so the caption starts at the time.
            PanelKickerLine(head: time, detail: " · \(age)")
        }
    }

    private var spokenAge: String {
        ClipRow.ageFormatter.localizedString(for: clip.createdAt, relativeTo: .now)
    }

    var body: some View {
        content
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
            .focusable()
            .onKeyPress(.return) { copyFile(); return .handled }
            .onKeyPress(.space) { onQuickLook(); return .handled }
            .onKeyPress(.delete) { onRemove(); return .handled }
            .contextMenu {
                if !targets.isEmpty {
                    Menu(String(localized: "Send to agent")) { sendButtons }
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
                ForEach(targets) { member in
                    Button(String(localized: "Send to \(member.title)")) { send(to: member) }
                }
            }
            .task(id: clip.url) { await loadThumbnail() }
    }

    @ViewBuilder
    private var content: some View {
        switch card {
        case .hero: heroTile
        case .thumb: thumbTile
        case nil: if layout == .grid { gridTile } else { listRow }
        }
    }

    private var heroTile: some View {
        VStack(alignment: .leading, spacing: 8 * panelScale) {
            preview
            HStack(spacing: 8 * panelScale) {
                Text(verbatim: clip.name)
                    .panelMachineText()
                    .foregroundColor(TerminalColors.primaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    Text(verbatim: ClipStore.relativeTime(from: clip.createdAt, to: context.date))
                        .panelFont(size: 11)
                        .foregroundColor(TerminalColors.secondaryText)
                        .fixedSize()
                }
            }
            actions.frame(minHeight: 24 * panelScale)
        }
    }

    /// The day takes the place of "today": a small picture has no section header to say it.
    private var thumbTile: some View {
        VStack(alignment: .leading, spacing: 3 * panelScale) {
            preview
            Text(verbatim: Calendar.current.isDateInToday(clip.createdAt) ? time : caption)
                .panelFont(size: 10, tabular: true)
                .foregroundColor(TerminalColors.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private var listRow: some View {
        HStack(alignment: .top, spacing: 12 * panelScale) {
            preview
                .frame(width: 164 * panelScale)

            VStack(alignment: .leading, spacing: 6 * panelScale) {
                kicker
                Text(verbatim: clip.name)
                    .panelMachineText()
                    .foregroundColor(isActive ? TerminalColors.primaryText : TerminalColors.secondaryText)
                    .lineLimit(2)
                    .truncationMode(.middle)
                actions
                    .padding(.top, 2 * panelScale)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8 * panelScale)
    }

    /// Three to a row: the picture and its time; the actions take the time's line while the tile is active.
    private var gridTile: some View {
        VStack(alignment: .leading, spacing: 4 * panelScale) {
            preview
            // The caption keeps its line, so the tile never changes height; the actions sit over it.
            let showsActions = isActive && !targets.isEmpty
            kicker
                .opacity(showsActions ? 0 : 1)
                .overlay(alignment: .leading) { if showsActions { actions } }
        }
    }

    private var actions: some View {
        HStack(spacing: 12 * panelScale) {
            if !targets.isEmpty {
                Menu {
                    sendButtons
                } label: {
                    PanelTextActionLabel(title: "Send to agent", role: .quiet, size: .small)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
            }
            // In the grid a click on the picture already copies, and the pair would nearly fill a column.
            if layout == .list { PanelTextAction(title: "Copy", role: .quiet, size: .small, action: copyFile) }
        }
    }

    @ViewBuilder
    private var sendButtons: some View {
        ForEach(targets) { member in
            Button(member.title) { send(to: member) }
        }
    }

    private func loadThumbnail() async {
        // A small one cached by a list or grid would be soft as the large picture.
        if let cached = ClipThumbnailCache.images.object(forKey: clip.url as NSURL), card != .hero || max(cached.size.width, cached.size.height) > 300 * panelScale {
            thumbnail = cached
            isDark = ClipThumbnailCache.luminance.object(forKey: clip.url as NSURL).map { $0.doubleValue < ClipThumbnailCache.darkThreshold } ?? false
            return
        }
        let request = QLThumbnailGenerator.Request(
            fileAt: clip.url,
            size: CGSize(width: (card == .hero ? 560 : 240) * panelScale, height: (card == .hero ? 350 : 150) * panelScale),
            scale: NSScreen.main?.backingScaleFactor ?? 2,
            representationTypes: .thumbnail
        )
        let representation = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request)
        guard !Task.isCancelled, let image = representation?.nsImage else { return }
        ClipThumbnailCache.images.setObject(image, forKey: clip.url as NSURL)
        let mean = ClipThumbnailCache.meanLuminance(of: image)
        ClipThumbnailCache.luminance.setObject(NSNumber(value: mean), forKey: clip.url as NSURL)
        isDark = mean < ClipThumbnailCache.darkThreshold
        withAnimation(motion) { thumbnail = image }
    }

    /// The screenshot itself, on the page's ground. The fixed ratio sets its size; the picture fills it from an overlay
    /// and is clipped, so a wide capture can't push past its column. Click copies; dragging hands it over.
    private var preview: some View {
        let shape = RoundedRectangle(cornerRadius: themedRadius(6 * panelScale), style: .continuous)
        return Color.clear
            .aspectRatio(card == .hero ? Self.heroAspectRatio : card == .thumb || layout == .grid ? Self.gridAspectRatio : Self.listAspectRatio, contentMode: .fit)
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
                if thumbnail != nil, !isDark, ThemeStore.shared.resolved.colorScheme != .light {
                    NightPalette.ground.opacity(isActive ? 0 : 0.12)
                        .animation(motion, value: isActive)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                if isFocused {
                    shape.strokeBorder(TerminalColors.secondaryText, lineWidth: 2)
                        .allowsHitTesting(false)
                }
            }
            .overlay {
                if isCopied {
                    ZStack {
                        NightPalette.ground.opacity(0.9)
                        Text(verbatim: feedback)
                            .panelFont(size: 11, weight: .semibold)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 6)
                            .foregroundColor(TerminalColors.primaryText)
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
                hasUsedClips = true
                return NSItemProvider(object: clip.url as NSURL)
            }
    }

    private func copyFile() {
        // The capture can be moved or deleted while its row is still on the page.
        guard FileManager.default.fileExists(atPath: clip.url.path) else {
            showCopiedFeedback(String(localized: "File not found"))
            return
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        guard pasteboard.writeObjects([clip.url as NSURL]) else {
            showCopiedFeedback(String(localized: "Couldn't copy"))
            return
        }
        hasUsedClips = true
        showCopiedFeedback()
    }

    private func copyPath() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(clip.url.path, forType: .string)
        showCopiedFeedback()
    }

    private func send(to member: FlockMember) {
        Task { @MainActor in
            let sent = await ScreenHandoff.give(clip.url, to: member)
            let message = sent ? String(localized: "Sent to \(member.title)") : String(localized: "Couldn't send")
            AccessibilityNotification.Announcement(message).post()
            showCopiedFeedback(message)
        }
    }

    private func showCopiedFeedback(_ message: String = String(localized: "Copied")) {
        feedback = message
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
