import Foundation

/// "Check my setup": what lazyNotch already knows, turned into rows. Pure, so reading it can never
/// make macOS ask for anything.
nonisolated enum SetupCheck {
    /// Only `works` and `problem` count in the summary.
    enum Status: Equatable, Sendable { case works, problem, neutral, checking }
    enum Group: CaseIterable, Sendable { case agents, thisMac, permissions }

    enum Pane: String, Sendable {
        case calendars = "Privacy_Calendars"
        case reminders = "Privacy_Reminders"
        case accessibility = "Privacy_Accessibility"
        case automation = "Privacy_Automation"
        case filesAndFolders = "Privacy_FilesAndFolders"

        var url: URL? { URL(string: "x-apple.systempreferences:com.apple.preference.security?\(rawValue)") }
    }

    enum Fix: Equatable, Sendable {
        /// The `HookHealthItem.id` whose hooks to install again.
        case reconnect(String)
        case codexSteps
        case runSetup
        case settings(Pane)
        /// Troubleshooting on the docs site, at this anchor.
        case docs(String)

        var docsURL: URL? {
            guard case .docs(let anchor) = self else { return nil }
            return URL(string: "https://harshaannihal.github.io/lazynotch/docs/troubleshooting.html#\(anchor)")
        }
    }

    enum Access: Equatable, Sendable { case granted, denied, notAsked }
    enum Folder: Equatable, Sendable { case opened, refused, missing, notTried }

    /// What is already known about one permission that something switched on would use.
    enum Permission: Equatable, Sendable {
        case calendar(Access)
        case reminders(Access)
        case accessibility(trusted: Bool)
        case musicAutomation(refused: Bool)
        case terminalAutomation(refused: Bool)
        case screenshotFolder(Folder)
    }

    struct Row: Identifiable, Equatable, Sendable {
        let id: String
        let group: Group
        let status: Status
        let title: String
        var detail: String? = nil
        /// How long ago the last event came, shown at the end of the line.
        var when: String? = nil
        var fix: Fix? = nil
    }

    struct Summary: Equatable {
        let works: Int
        let needsYou: Int
        var total: Int { works + needsYou }
    }

    struct Inputs {
        var agents: [HookHealthItem]
        /// nil while the check is running.
        var codex: CodexHookReadiness?
        /// Only since the app started.
        var lastEventAt: [AgentProvider: Date]
        var pythonOK: Bool?
        var socketExists: Bool
        var permissions: [Permission]
        var now = Date()
        var locale = Locale.current
    }

    static func summary(_ rows: [Row]) -> Summary {
        Summary(works: rows.count { $0.status == .works }, needsYou: rows.count { $0.status == .problem })
    }

    static func rows(_ inputs: Inputs) -> [Row] {
        agentRows(inputs) + macRows(inputs) + inputs.permissions.map(permissionRow)
    }

    private static func agentRows(_ inputs: Inputs) -> [Row] {
        let connected = inputs.agents.filter(\.isConnected)
        guard !connected.isEmpty else {
            return [Row(id: "noAgent", group: .agents, status: .problem, title: String(localized: "No agent is connected"), fix: .runSetup)]
        }
        let claudeCount = connected.count { $0.provider == .claude }
        return connected.map { agentRow($0, claudeCount: claudeCount, inputs: inputs) }
    }

    private static func agentRow(_ item: HookHealthItem, claudeCount: Int, inputs: Inputs) -> Row {
        let agentName = item.provider == .claude ? String(localized: "Claude Code") : item.provider.displayName
        let name = if claudeCount > 1, let account = item.accountName { "\(agentName) · \(account)" } else { agentName }
        func row(_ status: Status, _ title: String, _ detail: String? = nil, _ fix: Fix? = nil) -> Row {
            Row(id: item.id, group: .agents, status: status, title: title, detail: detail, fix: fix)
        }
        // The python row below carries this one problem; repeating it per agent would count it twice.
        if item.isPythonMissing { return row(.neutral, name, String(localized: "Waiting for python3")) }
        if case .broken(let reason) = item.state {
            return row(.problem, String(localized: "\(name) hook isn't working"), reason, .reconnect(item.id))
        }
        if case .unknown = item.state { return row(.checking, name, String(localized: "Checking…")) }

        // Events carry no account, so a time would be a guess once there are several Claude accounts.
        let shared = item.provider == .claude && claudeCount > 1
        let lastEvent = shared ? nil : inputs.lastEventAt[item.provider]

        if item.provider == .codex {
            switch inputs.codex {
            case .needsApproval:
                return row(.problem, String(localized: "Codex hook not approved"), String(localized: "Run /hooks in Codex"), .codexSteps)
            case .disabled:
                return row(.problem, String(localized: "Codex hooks are disabled"), String(localized: "Run /hooks in Codex"), .codexSteps)
            case .notRegistered:
                return row(.problem, String(localized: "Codex can't find the hooks"), nil, .reconnect(item.id))
            case .unverified where lastEvent == nil:
                return row(.neutral, String(localized: "Codex approval couldn't be checked"), String(localized: "Run /hooks in Codex"), .codexSteps)
            case nil where lastEvent == nil:
                return row(.checking, name, String(localized: "Checking Codex approval…"))
            case .approved, .unverified, nil:
                break
            }
        }

        if let lastEvent {
            let formatter = RelativeDateTimeFormatter()
            formatter.locale = inputs.locale
            formatter.unitsStyle = .abbreviated
            var heard = row(.works, String(localized: "\(name) sends events"))
            heard.when = formatter.localizedString(for: min(lastEvent, inputs.now), relativeTo: inputs.now)
            return heard
        }
        return row(.works, String(localized: "\(name) is connected"), shared ? nil : String(localized: "No events since lazyNotch opened"))
    }

    private static func macRows(_ inputs: Inputs) -> [Row] {
        let python = switch inputs.pythonOK {
        case true?:
            Row(id: "python", group: .thisMac, status: .works, title: String(localized: "Python for the hooks"))
        case false?:
            Row(id: "python", group: .thisMac, status: .problem, title: String(localized: "Python for the hooks is missing"),
                detail: String(localized: "Run xcode-select --install in Terminal"), fix: .docs("connection"))
        case nil:
            Row(id: "python", group: .thisMac, status: .checking, title: String(localized: "Python for the hooks"), detail: String(localized: "Checking…"))
        }
        let socket = inputs.socketExists
            ? Row(id: "socket", group: .thisMac, status: .works, title: String(localized: "lazyNotch is listening"))
            : Row(id: "socket", group: .thisMac, status: .problem, title: String(localized: "lazyNotch isn't listening"),
                  detail: String(localized: "Quit lazyNotch and open it again"), fix: .docs("connection"))
        return [python, socket]
    }

    private static func permissionRow(_ permission: Permission) -> Row {
        func row(_ id: String, _ status: Status, _ title: String, _ detail: String? = nil, _ fix: Fix? = nil) -> Row {
            Row(id: id, group: .permissions, status: status, title: title, detail: detail, fix: fix)
        }
        let notTried = String(localized: "Not tried yet")
        let refused = String(localized: "Refused last time")
        switch permission {
        case .calendar(let access):
            let title = String(localized: "Calendar, for Day")
            switch access {
            case .granted: return row("calendar", .works, title)
            case .denied: return row("calendar", .problem, String(localized: "Calendar access is off"), nil, .settings(.calendars))
            case .notAsked: return row("calendar", .neutral, title, notTried)
            }
        case .reminders(let access):
            let title = String(localized: "Reminders, for Day")
            switch access {
            case .granted: return row("reminders", .works, title)
            case .denied: return row("reminders", .problem, String(localized: "Reminders access is off"), nil, .settings(.reminders))
            case .notAsked: return row("reminders", .neutral, title, notTried)
            }
        case .accessibility(let trusted):
            return trusted
                ? row("accessibility", .works, String(localized: "Accessibility, for double-tap"))
                : row("accessibility", .problem, String(localized: "Accessibility access is off"), String(localized: "Double-tap can't open the panel"), .settings(.accessibility))
        // Automation can't be read without asking: neither pass nor fail.
        case .musicAutomation(let isRefused):
            return row("music", .neutral, String(localized: "Automation, for Music"),
                       isRefused ? refused : String(localized: "Not refused since lazyNotch opened"), isRefused ? .settings(.automation) : nil)
        case .terminalAutomation(let isRefused):
            return row("terminal", .neutral, String(localized: "Automation, for terminal tabs"),
                       isRefused ? refused : String(localized: "Not refused since lazyNotch opened"), isRefused ? .settings(.automation) : nil)
        case .screenshotFolder(let folder):
            let title = String(localized: "Screenshot folder, for Screens")
            switch folder {
            case .opened: return row("folder", .neutral, title, String(localized: "Opened last time"))
            case .refused: return row("folder", .neutral, title, refused, .settings(.filesAndFolders))
            case .missing: return row("folder", .neutral, title, String(localized: "Screenshot folder not found"))
            case .notTried: return row("folder", .neutral, title, notTried)
            }
        }
    }
}
