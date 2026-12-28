import AppKit
import SwiftUI
import XCTest
@testable import lazynotch

/// Offscreen checks of the drawn mascots. Set `TEST_RUNNER_MASCOT_SHEETS=<absolute dir>` to also write contact sheets.
@MainActor
final class MascotDrawingTests: XCTestCase {
    static let faces: [MascotKind] = [.faceOrb, .faceCat, .faceDog, .faceHamster]
    static let new = faces + [.crab]
    static let moods: [PetMood] = [.needsYou, .working, .idle, .asleep]
    static let looks: [MascotFaceArt.Look] = [.needsYou, .working, .idle, .asleep, .done, .error, .thinking]

    /// The opaque pixels' bounds, in points.
    private func bounds(_ view: some View, scale: CGFloat) throws -> CGRect {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        let image = try XCTUnwrap(renderer.cgImage)
        let w = image.width, h = image.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let context = try XCTUnwrap(CGContext(
            data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var minX = w, minY = h, maxX = -1, maxY = -1
        for y in 0..<h {
            for x in 0..<w where pixels[(y * w + x) * 4 + 3] > 24 {
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= 0 else { return .null }
        return CGRect(x: CGFloat(minX) / scale, y: CGFloat(minY) / scale,
                      width: CGFloat(maxX - minX + 1) / scale, height: CGFloat(maxY - minY + 1) / scale)
    }

    private func held(_ kind: MascotKind, _ mood: PetMood, size: CGFloat = 22, emotion: MascotEmotion.Kind = .neutral) -> some View {
        MascotView(kind: kind, mood: mood, size: size, emotion: emotion, color: .green, eye: .black, accessory: nil)
            .frame(width: size * 3, height: size * 3)
            .environment(\.isAnimationPaused, true)
    }

    private func png(_ view: some View) throws -> Data {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return try XCTUnwrap(NSBitmapImageRep(cgImage: XCTUnwrap(renderer.cgImage)).representation(using: .png, properties: [:]))
    }

    func testEveryNewKindHasALabelAndDrawsInEveryMood() throws {
        for kind in Self.new {
            XCTAssertFalse(kind.displayName.isEmpty)
            XCTAssertEqual(MascotChoice(rawValue: kind.rawValue), .mascot(kind))
            for mood in Self.moods {
                XCTAssertFalse(try bounds(held(kind, mood), scale: 2).isNull, "\(kind) \(mood) draws nothing")
            }
        }
    }

    func testExistingKindsKeepTheirRawValuesAndReach() {
        XCTAssertEqual(MascotKind.allCases.prefix(8).map(\.rawValue), ["claude", "codex", "devin", "gopherPixel", "gopher2bit", "ferris", "bot", "owl"])
        for kind in [MascotKind.bot, .owl] {
            XCTAssertEqual(MascotView.spread(kind: kind, size: 15, accessory: .party), 0)
            XCTAssertEqual(MascotView.overhang(kind: kind, mood: .needsYou, size: 15, accessory: .party), 0)
        }
    }

    func testStillFrameIsTheSameAtTwoTimes() throws {
        for kind in Self.new {
            for mood in Self.moods {
                let first = try png(held(kind, mood))
                Thread.sleep(forTimeInterval: 0.12)
                XCTAssertEqual(first, try png(held(kind, mood)), "\(kind) \(mood)")
            }
        }
    }

    func testEmotionsOnlyChangeAnIdleFace() {
        XCTAssertEqual(MascotFaceArt.look(mood: .idle, emotion: .elated, thinking: false), .done)
        XCTAssertEqual(MascotFaceArt.look(mood: .idle, emotion: .sob, thinking: false), .error)
        XCTAssertEqual(MascotFaceArt.look(mood: .working, emotion: .sob, thinking: false), .working)
        XCTAssertEqual(MascotFaceArt.look(mood: .needsYou, emotion: .happy, thinking: true), .needsYou)
    }

    func testEyesLookTowardThePointerInScreenCoordinates() {
        let centre = CGPoint(x: 500, y: 900)
        // Screen y points up, the canvas's points down: a pointer below the face looks down.
        XCTAssertGreaterThan(MascotFaceArt.gaze(pointer: CGPoint(x: 500, y: 300), centre: centre).y, 0.9)
        XCTAssertLessThan(MascotFaceArt.gaze(pointer: CGPoint(x: 100, y: 900), centre: centre).x, -0.9)
        XCTAssertEqual(MascotFaceArt.gaze(pointer: centre, centre: centre), .zero)
    }

    /// Every look, a few seconds of frames and the gaze extremes stay inside the reported overhang and spread.
    func testReportedReachCoversEveryFrameOfEveryFaceWithEveryAccessory() throws {
        let worn: [MascotAccessory?] = [nil] + MascotAccessory.allCases
        for kind in Self.faces {
            for accessory in worn {
                for size in [CGFloat(15), 64] {
                    let union = try union(of: kind, size: size, accessory: accessory)
                    let over = MascotView.overhang(kind: kind, mood: .working, size: size, accessory: accessory)
                    let spread = MascotView.spread(kind: kind, size: size, accessory: accessory)
                    let name = "\(kind) \(accessory?.rawValue ?? "bare") \(size)"
                    XCTAssertLessThanOrEqual(size - union.minY, over + 0.5, "\(name) top")
                    XCTAssertLessThanOrEqual(size - union.minX, spread + 0.5, "\(name) left")
                    XCTAssertLessThanOrEqual(union.maxX - 2 * size, spread + 0.5, "\(name) right")
                }
            }
        }
    }

    /// The drawn bounds in a canvas three squares wide, the mascot's own square in the middle.
    private func union(of kind: MascotKind, size: CGFloat, accessory: MascotAccessory?) throws -> CGRect {
        let frames = Canvas { gc, canvas in
            for look in Self.looks {
                for step in 0..<24 {
                    for gaze in [CGPoint.zero, CGPoint(x: -1, y: -0.2), CGPoint(x: 1, y: -0.2), CGPoint(x: 0, y: -1)] {
                        MascotFaceArt.draw(
                            gc, canvas: canvas, size: size, kind: kind, look: look, t: Double(step) * 0.29,
                            gaze: gaze, accessory: accessory
                        )
                    }
                }
            }
        }
        return try bounds(frames.frame(width: size * 3, height: size * 3), scale: size < 30 ? 8 : 3)
    }

    func testAccessorySettingRoundTripsAndDefaultsToNone() {
        let defaults = UserDefaults(suiteName: "mascot-accessory-\(UUID())")!
        let settings = MascotSettings(defaults: defaults)
        XCTAssertNil(settings.accessory)
        for accessory in MascotAccessory.allCases {
            XCTAssertFalse(accessory.displayName.isEmpty)
            settings.setAccessory(accessory)
            XCTAssertEqual(MascotSettings(defaults: defaults).accessory, accessory)
        }
        settings.setAccessory(nil)
        XCTAssertNil(MascotSettings(defaults: defaults).accessory)
    }

    func testTheAccessoryPickerFollowsTheChosenFaces() {
        let defaults = UserDefaults(suiteName: "mascot-face-\(UUID())")!
        defaults.set(true, forKey: AppSettings.mascotsEnabledKey)
        let settings = MascotSettings(defaults: defaults)
        XCTAssertNil(settings.chosenFace)
        settings.setChoice(.mascot(.faceCat), for: .codex)
        XCTAssertEqual(settings.chosenFace, .faceCat)
    }

    func testNoCrabPoseLeavesItsSquare() throws {
        for size in [CGFloat(15), 64] {
            let frames = Canvas { gc, canvas in
                for mood in Self.moods {
                    for emotion in [MascotEmotion.Kind.neutral, .happy, .sad] {
                        for thinking in [false, true] {
                            for frame in 0..<28 {
                                MascotCrab.draw(
                                    gc, canvas: canvas, size: size,
                                    pose: MascotCrab.pose(mood: mood, emotion: emotion, thinking: thinking, frame: frame),
                                    sweating: true, color: .green, eye: .black
                                )
                            }
                        }
                    }
                }
            }
            let union = try bounds(frames.frame(width: size * 3, height: size * 3), scale: 8)
            let square = CGRect(x: size, y: size, width: size, height: size).insetBy(dx: -0.25, dy: -0.25)
            XCTAssertTrue(square.contains(union), "\(union) leaves \(square)")
            XCTAssertEqual(MascotView.overhang(kind: .crab, mood: .needsYou, size: size, accessory: .party), 0)
            XCTAssertEqual(MascotView.spread(kind: .crab, size: size, accessory: .party), 0)
        }
    }

    func testTheCrabIsShownInsideItsSquare() throws {
        let size: CGFloat = 40
        let shown = MascotView(kind: .crab, mood: .working, size: size, color: .green, accessory: nil).padding(size).environment(\.isAnimationPaused, true)
        let square = CGRect(x: size, y: size, width: size, height: size).insetBy(dx: -0.25, dy: -0.25)
        let drawn = try bounds(shown, scale: 8)
        XCTAssertTrue(square.contains(drawn), "\(drawn) leaves \(square)")
        XCTAssertEqual(drawn.maxY, square.maxY, accuracy: 0.6, "it stands on the bottom edge")
    }

    func testCrabPosesFollowTheMood() {
        func pose(_ mood: PetMood, _ emotion: MascotEmotion.Kind = .neutral, thinking: Bool = false, frame: Int = 0) -> MascotCrab.Pose {
            MascotCrab.pose(mood: mood, emotion: emotion, thinking: thinking, frame: frame)
        }
        // Working alternates the pincers, needs-you raises one and waves it.
        XCTAssertEqual(pose(.working).left.y, pose(.working, frame: 1).right.y)
        XCTAssertNotEqual(pose(.working).left.y, pose(.working).right.y)
        XCTAssertEqual(pose(.needsYou).right.y, 0)
        XCTAssertNotEqual(pose(.needsYou).right, pose(.needsYou, frame: 1).right)
        XCTAssertEqual(pose(.idle).eyes, .open)
        XCTAssertEqual(pose(.idle, frame: 13).eyes, .shut)
        XCTAssertEqual(pose(.asleep).eyes, .shut)
        XCTAssertEqual(pose(.idle, .elated).left.y, 0)
        XCTAssertEqual(pose(.idle, .sob).eyes, .half)
        XCTAssertGreaterThan(pose(.working, thinking: true).dots, 0)
        XCTAssertEqual(pose(.needsYou, thinking: true), pose(.needsYou))
    }

    // MARK: Contact sheets

    func testWriteContactSheets() throws {
        guard let dir = ProcessInfo.processInfo.environment["MASCOT_SHEETS"], !dir.isEmpty else {
            throw XCTSkip("set TEST_RUNNER_MASCOT_SHEETS to write the sheets")
        }
        let out = URL(fileURLWithPath: dir, isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        for size in [CGFloat(64), 18, 15] {
            try png(moodSheet(size: size)).write(to: out.appendingPathComponent("moods-\(Int(size)).png"))
            try png(accessorySheet(size: size)).write(to: out.appendingPathComponent("accessories-\(Int(size)).png"))
            try png(crabSheet(size: size)).write(to: out.appendingPathComponent("crab-\(Int(size)).png"))
        }
    }

    /// Kinds down, moods across, with the glow the creature puts behind a mascot.
    private func moodSheet(size: CGFloat) -> some View {
        let columns: [(String, PetMood, MascotEmotion.Kind)] = [
            ("needs you", .needsYou, .neutral), ("working", .working, .neutral), ("idle", .idle, .neutral),
            ("asleep", .asleep, .neutral), ("done", .idle, .happy), ("error", .idle, .sad),
        ]
        return Grid(horizontalSpacing: size * 0.7, verticalSpacing: size * 0.8) {
            GridRow { ForEach(columns, id: \.0) { Text($0.0).font(.system(size: 8)).foregroundStyle(.gray) } }
            ForEach(Self.new) { kind in
                GridRow {
                    ForEach(columns, id: \.0) { column in self.cell(kind, column.1, column.2, size: size) }
                }
            }
        }
        .padding(size)
        .background(.black)
    }

    /// Faces down, accessories across, while working.
    private func accessorySheet(size: CGFloat) -> some View {
        Grid(horizontalSpacing: size * 0.7, verticalSpacing: size * 0.8) {
            GridRow { ForEach(MascotAccessory.allCases) { Text($0.rawValue).font(.system(size: 8)).foregroundStyle(.gray) } }
            ForEach(Self.faces) { kind in
                GridRow {
                    ForEach(MascotAccessory.allCases) { accessory in
                        self.cell(kind, .working, .neutral, size: size, accessory: accessory)
                    }
                }
            }
        }
        .padding(size)
        .background(.black)
    }

    /// The crab's optional poses and both ticks of the moving ones, on the amber needs-you fill and the rest.
    private func crabSheet(size: CGFloat) -> some View {
        let poses: [(String, PetMood, MascotEmotion.Kind, Bool, Bool, Int)] = [
            ("needs 1", .needsYou, .neutral, false, false, 0), ("needs 2", .needsYou, .neutral, false, false, 1),
            ("work 1", .working, .neutral, false, false, 0), ("work 2", .working, .neutral, false, false, 1),
            ("idle", .idle, .neutral, false, false, 0), ("blink", .idle, .neutral, false, false, 13),
            ("asleep", .asleep, .neutral, false, false, 0), ("happy", .idle, .happy, false, false, 0),
            ("sad", .idle, .sad, false, false, 0), ("think", .working, .neutral, true, false, 0),
            ("sweat", .working, .neutral, false, true, 0),
        ]
        let palette = ResolvedTheme.resolve(pack: .night, overrides: ThemeOverrides(), increaseContrast: false).palette
        return HStack(spacing: size * 0.6) {
            ForEach(poses, id: \.0) { item in
                VStack(spacing: 6) {
                    Text(item.0).font(.system(size: 8)).foregroundStyle(.gray)
                    Canvas { gc, canvas in
                        MascotCrab.draw(
                            gc, canvas: canvas, size: size,
                            pose: MascotCrab.pose(mood: item.1, emotion: item.2, thinking: item.3, frame: item.5),
                            sweating: item.4, color: item.1.bandColor(in: palette), eye: palette.bandOnAccent
                        )
                    }
                    .frame(width: size, height: size)
                }
            }
        }
        .padding(size)
        .background(.black)
    }

    private func cell(_ kind: MascotKind, _ mood: PetMood, _ emotion: MascotEmotion.Kind, size: CGFloat, accessory: MascotAccessory? = nil) -> some View {
        let color = mood.bandColor(in: ResolvedTheme.resolve(pack: .night, overrides: ThemeOverrides(), increaseContrast: false).palette)
        return MascotView(kind: kind, mood: mood, size: size, emotion: emotion, color: color, eye: .black, accessory: accessory)
            .shadow(color: color.opacity(mood == .asleep ? 0.06 : 0.8), radius: size * 0.22, y: size * 0.066)
            .environment(\.isAnimationPaused, true)
    }
}
