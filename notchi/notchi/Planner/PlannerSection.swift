import SwiftUI

enum PlannerSection: String, CaseIterable {
    case today, focus, notes

    static let storageKey = "plannerSection"

    var title: LocalizedStringKey {
        switch self {
        case .today: "Today"
        case .focus: "Focus"
        case .notes: "Notes"
        }
    }
}
