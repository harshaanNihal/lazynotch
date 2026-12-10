import SwiftUI

extension DragGesture.Value {
    /// A press that barely moved: a click. Buttons fire on release, so a press dragged away is cancelled.
    var isClick: Bool { hypot(translation.width, translation.height) < 6 }
}
