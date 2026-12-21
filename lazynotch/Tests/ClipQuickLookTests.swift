import AppKit
import Carbon.HIToolbox
import XCTest
@testable import lazynotch

@MainActor
final class ClipQuickLookTests: XCTestCase {
    private let urlA = URL(fileURLWithPath: "/tmp/shot-a.png")
    private let urlB = URL(fileURLWithPath: "/tmp/shot-b.png")
    private let urlC = URL(fileURLWithPath: "/tmp/shot-c.png")

    private func makeClips() -> [Clip] {
        [
            Clip(url: urlA, name: "shot-a.png", createdAt: Date(timeIntervalSince1970: 300)),
            Clip(url: urlB, name: "shot-b.png", createdAt: Date(timeIntervalSince1970: 200)),
            Clip(url: urlC, name: "shot-c.png", createdAt: Date(timeIntervalSince1970: 100)),
        ]
    }

    func testTargetSelectionFollowsMostRecentHoverOrFocus() {
        let controller = ClipQuickLookController()
        XCTAssertNil(controller.activeTargetURL)

        controller.setHoveredClip(urlA, isHovered: true)
        XCTAssertEqual(controller.activeTargetURL, urlA)

        controller.setFocusedClip(urlB)
        XCTAssertEqual(controller.activeTargetURL, urlB)

        controller.setHoveredClip(urlC, isHovered: true)
        XCTAssertEqual(controller.activeTargetURL, urlC)

        controller.setHoveredClip(urlC, isHovered: false)
        XCTAssertEqual(controller.activeTargetURL, urlB)

        controller.setFocusedClip(nil)
        XCTAssertNil(controller.activeTargetURL)
    }

    func testInitialPreviewIndexMatchesTargetOrFallsBackToFirstClip() {
        let clips = makeClips()
        XCTAssertEqual(ClipQuickLookController.initialPreviewIndex(for: urlB, in: clips), 1)
        XCTAssertEqual(
            ClipQuickLookController.initialPreviewIndex(for: URL(fileURLWithPath: "/tmp/missing.png"), in: clips),
            0
        )
        XCTAssertNil(ClipQuickLookController.initialPreviewIndex(for: urlA, in: []))
    }

    func testSteppedIndexMovesBetweenClipsAndStopsAtEdges() {
        XCTAssertNil(ClipQuickLookController.steppedIndex(current: 0, delta: -1, count: 3))
        XCTAssertEqual(ClipQuickLookController.steppedIndex(current: 0, delta: 1, count: 3), 1)
        XCTAssertEqual(ClipQuickLookController.steppedIndex(current: 2, delta: -1, count: 3), 1)
        XCTAssertNil(ClipQuickLookController.steppedIndex(current: 2, delta: 1, count: 3))
        XCTAssertEqual(ClipQuickLookController.steppedIndex(current: NSNotFound, delta: 1, count: 3), 1)
        XCTAssertNil(ClipQuickLookController.steppedIndex(current: 0, delta: 1, count: 0))
    }

    func testStillMotionStyleSkipsSourceFrameZoomAndTransitionImage() {
        let frame = NSRect(x: 40, y: 120, width: 140, height: 88)
        let image = NSImage(size: NSSize(width: 140, height: 88))

        XCTAssertEqual(ClipQuickLookController.sourceFrame(motionStyle: .still, cellFrame: frame), .zero)
        XCTAssertEqual(ClipQuickLookController.sourceFrame(motionStyle: .lively, cellFrame: frame), frame)
        XCTAssertEqual(ClipQuickLookController.sourceFrame(motionStyle: .calm, cellFrame: frame), frame)

        XCTAssertNil(ClipQuickLookController.transitionImage(motionStyle: .still, cachedImage: image))
        XCTAssertTrue(ClipQuickLookController.transitionImage(motionStyle: .lively, cachedImage: image) === image)
        XCTAssertTrue(ClipQuickLookController.transitionImage(motionStyle: .calm, cachedImage: image) === image)
    }

    func testKeyActionMappingWhileClosedAndWhileOpen() {
        XCTAssertEqual(
            ClipQuickLookController.keyAction(
                keyCode: UInt16(kVK_Space),
                modifiers: [],
                isRepeat: false,
                isPreviewVisible: false,
                canHandleShortcut: true,
                isPageVisible: true,
                hasTarget: true
            ),
            .open
        )
        XCTAssertNil(
            ClipQuickLookController.keyAction(
                keyCode: UInt16(kVK_Space),
                modifiers: [.command],
                isRepeat: false,
                isPreviewVisible: false,
                canHandleShortcut: true,
                isPageVisible: true,
                hasTarget: true
            )
        )
        XCTAssertNil(
            ClipQuickLookController.keyAction(
                keyCode: UInt16(kVK_Space),
                modifiers: [],
                isRepeat: true,
                isPreviewVisible: false,
                canHandleShortcut: true,
                isPageVisible: true,
                hasTarget: true
            )
        )
        XCTAssertNil(
            ClipQuickLookController.keyAction(
                keyCode: UInt16(kVK_Space),
                modifiers: [],
                isRepeat: false,
                isPreviewVisible: false,
                canHandleShortcut: true,
                isPageVisible: false,
                hasTarget: true
            )
        )

        XCTAssertEqual(
            ClipQuickLookController.keyAction(
                keyCode: UInt16(kVK_Space),
                modifiers: [],
                isRepeat: false,
                isPreviewVisible: true,
                canHandleShortcut: true,
                isPageVisible: false,
                hasTarget: false
            ),
            .close
        )
        XCTAssertEqual(
            ClipQuickLookController.keyAction(
                keyCode: UInt16(kVK_Escape),
                modifiers: [],
                isRepeat: false,
                isPreviewVisible: true,
                canHandleShortcut: false,
                isPageVisible: false,
                hasTarget: false
            ),
            .close
        )
        XCTAssertEqual(
            ClipQuickLookController.keyAction(
                keyCode: UInt16(kVK_LeftArrow),
                modifiers: [],
                isRepeat: false,
                isPreviewVisible: true,
                canHandleShortcut: true,
                isPageVisible: false,
                hasTarget: false
            ),
            .step(-1)
        )
        XCTAssertEqual(
            ClipQuickLookController.keyAction(
                keyCode: UInt16(kVK_RightArrow),
                modifiers: [],
                isRepeat: false,
                isPreviewVisible: true,
                canHandleShortcut: true,
                isPageVisible: false,
                hasTarget: false
            ),
            .step(1)
        )
    }
}
