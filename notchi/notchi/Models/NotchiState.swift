import Foundation

enum NotchiTask: String, CaseIterable {
    case idle, working, sleeping, compacting, waiting
}

struct NotchiState: Equatable {
    var task: NotchiTask

    static let idle = NotchiState(task: .idle)
}
