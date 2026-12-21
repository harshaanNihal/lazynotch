import Foundation

enum LazyNotchTask: String, CaseIterable {
    case idle, working, sleeping, compacting, waiting
}

struct LazyNotchState: Equatable {
    var task: LazyNotchTask

    static let idle = LazyNotchState(task: .idle)
}
