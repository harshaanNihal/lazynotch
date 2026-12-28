import SwiftUI

/// The pixel crab: lazyNotch's own drawing, on an 18 by 16 grid that stands on the bottom of its square.
/// Domed shell, eyes on stalks, two pincers and three legs a side. No pose leaves the grid.
enum MascotCrab {
    static let columns = 18
    static let rows = 16

    enum Eyes: Equatable { case open, half, shut }

    /// A pincer's top left cell.
    struct Claw: Equatable {
        var x: Int
        var y: Int
        var open = false
    }

    struct Pose: Equatable {
        var left = Claw(x: 0, y: 4)
        var right = Claw(x: 14, y: 4)
        var eyes = Eyes.open
        var lookingUp = false
        var slumped = false
        /// Thought dots above the right pincer, 0 to 3.
        var dots = 0
    }

    private static let openClaw = ["#..#", "#..#", "####", "####", ".##."]
    private static let closedClaw = [".##.", "####", "####", "####", ".##."]
    private static let shell = [
        "......######......",
        ".....########.....",
        "....##########....",
        "....##########....",
        ".....########.....",
        "......######......",
    ]
    private static let shellTop = 7
    /// The left side's legs, outer two then inner; the right side mirrors them.
    private static let outerLegs = [(4, 11), (3, 12), (2, 13), (2, 14), (2, 15), (5, 12), (4, 13), (4, 14), (4, 15)]
    private static let innerLeg = [(7, 13), (6, 14), (6, 15)]
    private static let drop = [".#", "##", "##"]

    private static func thinks(_ mood: PetMood, _ thinking: Bool) -> Bool { thinking && (mood == .working || mood == .idle) }

    /// Pose changes a second.
    static func fps(mood: PetMood, thinking: Bool) -> Double {
        if thinks(mood, thinking) { return 2 }
        return mood == .working ? 3 : 4
    }

    /// Frame 0 is the still frame.
    static func pose(mood: PetMood, emotion: MascotEmotion.Kind, thinking: Bool, frame: Int) -> Pose {
        var pose = Pose()
        if thinks(mood, thinking) {
            pose.lookingUp = true
            pose.dots = frame == 0 ? 3 : frame % 4
            pose.right.y = 6
            return pose
        }
        switch mood {
        case .working:
            let leftUp = frame % 2 == 0
            pose.left = Claw(x: 0, y: leftUp ? 3 : 6, open: leftUp)
            pose.right = Claw(x: 14, y: leftUp ? 6 : 3, open: !leftUp)
        case .needsYou:
            let out = frame % 2 == 0
            pose.right = Claw(x: out ? 14 : 13, y: 0, open: out)
        case .asleep:
            pose.left.y = 11
            pose.right.y = 11
            pose.eyes = .shut
        case .idle:
            switch emotion {
            case .happy, .elated:
                pose.left = Claw(x: 0, y: 0, open: true)
                pose.right = Claw(x: 14, y: 0, open: true)
            case .sad, .sob:
                pose.left.y = 11
                pose.right.y = 11
                pose.eyes = .half
                pose.slumped = true
            case .neutral:
                // One tick shut every 3.5 seconds at 4 ticks a second.
                if frame % 14 == 13 { pose.eyes = .shut }
            }
        }
        return pose
    }

    static func draw(
        _ gc: GraphicsContext, canvas: CGSize, size: CGFloat, pose: Pose, sweating: Bool, color: Color, eye: Color
    ) {
        let cell = size / CGFloat(columns)
        let origin = CGPoint(x: (canvas.width - size) / 2, y: (canvas.height + size) / 2 - CGFloat(rows) * cell)
        // Each colour is one path, so neighbouring cells leave no seams between them.
        var body = Path(), dark = Path()
        func add(_ path: inout Path, _ x: Int, _ y: Int, _ w: Int = 1, _ h: Int = 1) {
            path.addRect(CGRect(x: origin.x + CGFloat(x) * cell, y: origin.y + CGFloat(y) * cell,
                                width: CGFloat(w) * cell, height: CGFloat(h) * cell))
        }
        func stamp(_ path: inout Path, _ art: [String], _ x: Int, _ y: Int) {
            for (dy, row) in art.enumerated() {
                for (dx, mark) in row.enumerated() where mark == "#" { add(&path, x + dx, y + dy) }
            }
        }

        let sink = pose.slumped ? 1 : 0
        // Pincers on the ground stand where the outer legs were.
        let tucked = pose.left.y >= 11
        for (x, y) in (tucked ? [] : outerLegs) + innerLeg {
            add(&body, x, y)
            add(&body, columns - 1 - x, y)
        }
        stamp(&body, shell, 0, shellTop + sink)
        for claw in [pose.left, pose.right] {
            stamp(&body, claw.open ? openClaw : closedClaw, claw.x, claw.y)
            // The arm runs down the pincer's outer side, then in along the row to the shell.
            let onLeft = claw.x < columns / 3
            let arm = onLeft ? claw.x + 1 : claw.x + 2
            let elbow = onLeft ? arm + 1 : arm - 2
            if claw.y + 5 <= 9 {
                add(&body, arm, claw.y + 5, 1, 9 - (claw.y + 5) + 1)
                add(&body, elbow, 9 + sink, 2)
            } else if claw.y >= 11 {
                add(&body, arm, 10 + sink)
                add(&body, elbow, 10 + sink, 2)
            }
        }
        for x in [5, 10] {
            add(&body, x + 1, 6 + sink)
            switch pose.eyes {
            case .open:
                add(&body, x, 3 + sink, 3, 3)
                add(&dark, x + 1, pose.lookingUp ? 3 + sink : 4 + sink)
            case .half:
                add(&body, x, 4 + sink, 3, 2)
                add(&dark, x + 1, 5 + sink)
            case .shut:
                add(&body, x, 5 + sink, 3, 1)
            }
        }
        add(&dark, 8, 10 + sink, 2, 1)
        if pose.dots > 0 { add(&body, 14, 4) }
        if pose.dots > 1 { add(&body, 15, 2) }
        if pose.dots > 2 { add(&body, 16, 0, 2, 2) }

        gc.fill(body, with: .color(color))
        gc.fill(dark, with: .color(eye))
        if sweating {
            var water = Path()
            stamp(&water, drop, 2, 0)
            gc.fill(water, with: .color(Color(red: 0.43, green: 0.78, blue: 1)))
        }
    }
}
