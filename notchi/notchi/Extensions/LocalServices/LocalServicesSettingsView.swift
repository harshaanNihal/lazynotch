import SwiftUI

/// The watch list behind the Fleet view's service lights: add, rename, reorder and remove local URLs.
struct LocalServicesSettingsView: View {
    private let monitor = LocalServiceMonitor.shared
    @State private var newName = ""
    @State private var newURL = ""
    @State private var showsInvalidURL = false
    @State private var suggestions: [ListeningPort] = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.panelScale) private var panelScale

    var body: some View {
        VStack(alignment: .leading, spacing: SettingsLayout.sectionSpacing) {
            Text("Watch local web services, such as dev servers. Each is checked every 30 seconds and shows as a light in the Fleet view.")
                .panelFont(size: 11)
                .foregroundColor(TerminalColors.secondaryText)
                .fixedSize(horizontal: false, vertical: true)

            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    if monitor.services.isEmpty {
                        Text("No services yet. Add one below.")
                            .panelFont(size: 11)
                            .foregroundColor(TerminalColors.dimmedText)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.vertical, 8)
                    }
                    suggestionChips
                    ForEach(Array(monitor.services.enumerated()), id: \.element.id) { index, service in
                        LocalServiceSettingsRow(
                            service: service,
                            status: monitor.status(of: service),
                            canMoveUp: index > 0,
                            canMoveDown: index < monitor.services.count - 1,
                            rename: { name in rename(service, to: name) },
                            move: { offset in move(from: index, by: offset) },
                            remove: { monitor.services.removeAll { $0.id == service.id } }
                        )
                    }
                    addForm.padding(.top, 6)
                }
                // Add, remove and reorder slide the rows instead of snapping; nil under Still or Reduce Motion.
                .animation(Motion.select(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: monitor.services.map(\.id))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        // Listed in the Privacy ledger: lsof runs each time this screen opens, to suggest ports not yet watched.
        .task {
            suggestions = await Task.detached(priority: .utility) { ListeningPorts.scan() }.value
        }
    }

    @ViewBuilder
    private var suggestionChips: some View {
        let watched = Set(monitor.services.map { $0.url.absoluteString })
        let unwatched = suggestions.filter { !watched.contains($0.url.absoluteString) }
        if !unwatched.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Text("Listening on this Mac")
                    .panelKicker()
                    .accessibilityAddTraits(.isHeader)
                PortChipFlow(spacing: 6) {
                    ForEach(unwatched) { suggestion in
                        PanelTextAction(title: LocalizedStringKey(suggestion.label), icon: "plus", role: .quiet, size: .small, accessibilityLabel: String(localized: "Watch port \(suggestion.port), \(suggestion.command)")) {
                            monitor.services.append(LocalService(name: suggestion.command, url: suggestion.url))
                        }
                    }
                }
            }
        }
    }

    private var addForm: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                field("Name", text: $newName)
                    .frame(maxWidth: 110 * panelScale)
                field("http://localhost:3000", text: $newURL)
                PanelTextAction(title: "Add", icon: "plus", role: .alive, action: add)
            }
            if showsInvalidURL {
                Text("Enter an http or https URL.")
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.red)
            }
        }
        .onChange(of: newURL) { _, _ in showsInvalidURL = false }
    }

    private func field(_ prompt: LocalizedStringKey, text: Binding<String>) -> some View {
        TextField("", text: text, prompt: Text(prompt).foregroundColor(TerminalColors.dimmedText))
            .textFieldStyle(.plain)
            .settingsTextFieldStyle()
            .accessibilityLabel(Text(prompt))
            .onSubmit(add)
    }

    private func add() {
        guard let url = LocalService.url(from: newURL) else {
            showsInvalidURL = true
            return
        }
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        monitor.services.append(LocalService(name: name.isEmpty ? Self.defaultName(for: url) : name, url: url))
        newName = ""
        newURL = ""
    }

    private func rename(_ service: LocalService, to name: String) {
        guard let index = monitor.services.firstIndex(where: { $0.id == service.id }) else { return }
        monitor.services[index].name = name
    }

    private func move(from index: Int, by offset: Int) {
        let target = index + offset
        guard monitor.services.indices.contains(index), monitor.services.indices.contains(target) else { return }
        monitor.services.swapAt(index, target)
    }

    /// "localhost:3000" for a service added without a name.
    private static func defaultName(for url: URL) -> String {
        let host = url.host ?? url.absoluteString
        return url.port.map { "\(host):\($0)" } ?? host
    }
}

private struct LocalServiceSettingsRow: View {
    let service: LocalService
    let status: LocalServiceStatus
    let canMoveUp: Bool
    let canMoveDown: Bool
    let rename: (String) -> Void
    let move: (Int) -> Void
    let remove: () -> Void

    @State private var nameInput = ""
    @FocusState private var isNameFocused: Bool
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 6) {
            statusLight

            VStack(alignment: .leading, spacing: 2) {
                TextField("", text: $nameInput)
                    .textFieldStyle(.plain)
                    .panelFont(size: 12)
                    .foregroundColor(TerminalColors.primaryText)
                    .accessibilityLabel(Text("Name for \(service.url.absoluteString)"))
                    .focused($isNameFocused)
                    .onSubmit(saveName)
                Text(verbatim: service.url.absoluteString)
                    .panelFont(size: 10)
                    .foregroundColor(TerminalColors.dimmedText)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 0)

            iconButton("chevron.up", label: "Move up", isEnabled: canMoveUp) { move(-1) }
            iconButton("chevron.down", label: "Move down", isEnabled: canMoveDown) { move(1) }
            iconButton("xmark", label: "Remove", isEnabled: true, action: remove)
                .padding(.leading, 6)
        }
        .padding(.vertical, 4)
        .onAppear { nameInput = service.name }
        .onChange(of: service.name) { _, name in nameInput = name }
        .onChange(of: isNameFocused) { _, focused in
            if !focused { saveName() }
        }
        .onDisappear(perform: saveName)
    }

    private var statusLight: some View { LocalServiceStatusLight(status: status) }

    private func iconButton(
        _ systemImage: String,
        label: LocalizedStringKey,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .panelIcon(size: 10, weight: .semibold)
                .foregroundColor(isEnabled ? TerminalColors.secondaryText : TerminalColors.dimmedText.opacity(0.4))
                .frame(width: 24 * panelScale, height: 24 * panelScale)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!isEnabled)
        .help(Text(label))
        .accessibilityLabel(Text(label))
    }

    private func saveName() {
        let trimmed = nameInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            nameInput = service.name
        } else if trimmed != service.name {
            rename(trimmed)
        }
    }
}

/// Checking is an open arc, down a hollow ring, up a filled dot, so the state doesn't rest on colour alone.
/// A new row's first check closes the arc and, if the URL answers, fills it.
struct LocalServiceStatusLight: View {
    let status: LocalServiceStatus
    @Environment(\.panelScale) private var panelScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let color = LocalServiceLightsView.color(for: status)
        let size = 7 * panelScale
        let lineWidth: CGFloat = 1.4
        ZStack {
            Circle()
                .trim(from: 0, to: status == .unknown ? 0.75 : 1)
                .stroke(color, lineWidth: lineWidth)
                .rotationEffect(.degrees(-90))
                .padding(lineWidth / 2)
            Circle()
                .fill(color)
                .scaleEffect(status == .up ? 1 : 0.01)
                .opacity(status == .up ? 1 : 0)
        }
        .frame(width: size, height: size)
        .animation(Motion.pop(ThemeStore.shared.resolved.motion, reduceMotion: reduceMotion), value: status)
        .accessibilityElement()
        .accessibilityLabel(Text("Status"))
        .accessibilityValue(statusName)
    }

    private var statusName: String {
        switch status {
        case .up: String(localized: "Up")
        case .down: String(localized: "Down")
        case .unknown: String(localized: "Checking")
        }
    }
}

/// Wraps the port chips onto new rows instead of hiding the overflow in a sideways scroll.
private struct PortChipFlow: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(subviews, maxWidth: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, frame) in zip(subviews, arrange(subviews, maxWidth: bounds.width).frames) {
            subview.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func arrange(_ subviews: Subviews, maxWidth: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var origin = CGPoint.zero
        var rowHeight: CGFloat = 0
        var width: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if origin.x > 0, origin.x + size.width > maxWidth {
                origin = CGPoint(x: 0, y: origin.y + rowHeight + spacing)
                rowHeight = 0
            }
            frames.append(CGRect(origin: origin, size: size))
            width = max(width, origin.x + size.width)
            origin.x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (frames, CGSize(width: width, height: origin.y + rowHeight))
    }
}
