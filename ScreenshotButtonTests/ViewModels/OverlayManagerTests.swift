import AppKit
import CoreGraphics
import Foundation
import ScreenCaptureKit
import Testing

@testable import ScreenshotButton

/// The overlays are built but never shown: `show` is a no-op here.
@MainActor
@Suite("OverlayManager")
struct OverlayManagerTests {
    private let screenshots = FakeScreenshotManager()
    private let pasteboard = FakePasteboard()
    private let notifier = FakeNotifying()
    private let screen: NSScreen

    init() throws {
        // The display a frozen capture picks: the one under the pointer.
        let frames = NSScreen.screens.map(\.frame)
        let index = HitTesting.screenIndex(at: NSEvent.mouseLocation, in: frames)
        screen = try #require(index.map { NSScreen.screens[$0] } ?? NSScreen.main)
    }

    private func makeManager(windows: [CapturedWindow] = [], menus: [OpenMenu] = []) -> OverlayManager {
        let controller = CaptureController(
            enumerator: FakeSCShareableContent(result: .success(windows), menus: menus),
            capturer: Capturer(manager: screenshots),
            fileSink: FileSink(
                writer: FakeFileWriter(), opener: FakePreviewOpener(),
                nowProvider: { Date(timeIntervalSince1970: 0) },
                tempDirectoryProvider: { URL(fileURLWithPath: NSTemporaryDirectory()) }),
            clipboardSink: ClipboardSink(pasteboard: pasteboard),
            folderSink: FolderSink(
                writer: FakeFileWriter(), notifier: notifier,
                folderProvider: { URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true) },
                nowProvider: { Date(timeIntervalSince1970: 0) }))
        return OverlayManager(controller: controller, notifier: notifier, show: { _ in })
    }

    /// A still picture at one pixel per point, so cut sizes read as points.
    private func useScreenSizedPicture() async throws {
        let picture = try TestImage.blue(
            width: Int(screen.frame.width), height: Int(screen.frame.height), redBlock: .zero)
        await screenshots.setResult(.success(picture))
    }

    private func overlay(of manager: OverlayManager) throws -> OverlayView {
        try #require(manager.views.first)
    }

    /// A rect given from the bottom left of the test screen, in global Cocoa space.
    private func onScreen(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
        CGRect(x: screen.frame.minX + x, y: screen.frame.minY + y, width: width, height: height)
    }

    /// The enumerator reports Quartz coordinates.
    private func quartz(_ rect: CGRect) throws -> CGRect {
        let primary = try #require(NSScreen.screens.first { $0.frame.origin == .zero })
        return ScreenCoordinates.flipY(rect: rect, referenceHeight: primary.frame.height)
    }

    @Test("A live capture covers every display and takes no picture up front", .timeLimit(.minutes(1)))
    func liveCoversEveryDisplay() async {
        let manager = makeManager()
        manager.begin(mode: .area, sink: .toClipboard)
        await manager.presentTask?.value

        #expect(manager.panels.count == NSScreen.screens.count)
        #expect(await screenshots.lastTarget == nil)
        manager.dismiss()
    }

    @Test("A frozen capture pictures and covers only the display under the pointer", .timeLimit(.minutes(1)))
    func frozenCoversOneDisplay() async throws {
        try await useScreenSizedPicture()
        let manager = makeManager()
        manager.begin(mode: .area, sink: .toClipboard, freezesScreen: true)
        await manager.presentTask?.value

        #expect(manager.panels.count == 1)
        #expect(try overlay(of: manager).screen == screen)
        #expect(await screenshots.lastTarget == .fullScreen(displayID: screen.displayID))
        manager.dismiss()
    }

    @Test("A frozen area is cut from the picture, not captured again", .timeLimit(.minutes(1)))
    func frozenAreaIsCut() async throws {
        try await useScreenSizedPicture()
        let manager = makeManager()
        manager.begin(mode: .area, sink: .toClipboard, freezesScreen: true)
        await manager.presentTask?.value

        let area = onScreen(10, 20, 30, 40)
        manager.didCompleteArea(
            from: area.origin, to: CGPoint(x: area.maxX, y: area.maxY), on: try overlay(of: manager))
        await manager.deliveryTask?.value

        #expect(pasteboard.writtenImages.map(\.size) == [CGSize(width: 30, height: 40)])
        #expect(await screenshots.captureCount == 1)
        #expect(manager.panels.isEmpty)
        #expect(manager.controller.session.state == .idle)
    }

    @Test("A frozen full-screen capture delivers the whole picture", .timeLimit(.minutes(1)))
    func frozenFullScreen() async throws {
        try await useScreenSizedPicture()
        let manager = makeManager()
        manager.begin(mode: .fullScreen, sink: .toClipboard, freezesScreen: true)
        await manager.presentTask?.value

        manager.didClickFullScreen(on: try overlay(of: manager))
        await manager.deliveryTask?.value

        #expect(pasteboard.writtenImages.map(\.size) == [screen.frame.size])
        #expect(await screenshots.captureCount == 1)
    }

    @Test("A frozen window capture includes the window's open menu", .timeLimit(.minutes(1)))
    func frozenWindowIncludesMenu() async throws {
        try await useScreenSizedPicture()
        let window = CapturedWindow(
            id: 1, frame: try quartz(onScreen(10, 10, 100, 50)), title: "Doc", ownerName: "App", ownerPID: 7)
        let menu = OpenMenu(frame: try quartz(onScreen(110, 20, 30, 20)), ownerPID: 7)
        let manager = makeManager(windows: [window], menus: [menu])
        manager.begin(mode: .window, sink: .toClipboard, freezesScreen: true)
        await manager.presentTask?.value

        let point = onScreen(120, 30, 0, 0).origin
        manager.didClickWindow(at: point, on: try overlay(of: manager))
        await manager.deliveryTask?.value

        #expect(pasteboard.writtenImages.map(\.size) == [CGSize(width: 130, height: 50)])
    }

    @Test("If the picture fails, the user is told and no overlay appears", .timeLimit(.minutes(1)))
    func pictureFailureEndsSession() async {
        await screenshots.setResult(.failure(CaptureError.displayGone))
        let manager = makeManager()
        manager.begin(mode: .area, sink: .toClipboard, freezesScreen: true)
        await manager.presentTask?.value

        #expect(manager.panels.isEmpty)
        #expect(notifier.posts.map(\.title) == ["Capture failed"])
        #expect(manager.controller.session.state == .idle)
    }

    @Test("Missing Screen Recording permission is reported once", .timeLimit(.minutes(1)))
    func permissionDeniedIsReportedOnce() async {
        await screenshots.setResult(.failure(SCStreamError(.userDeclined)))
        let manager = makeManager()
        manager.begin(mode: .area, sink: .toClipboard, freezesScreen: true)
        await manager.presentTask?.value

        #expect(notifier.permissionDeniedKinds == [.screenRecording])
        #expect(notifier.posts.isEmpty)
        #expect(manager.controller.session.state == .idle)
    }

    @Test("Esc during the picture leaves no overlay behind", .timeLimit(.minutes(1)))
    func cancelWhileFreezing() async {
        let manager = makeManager()
        manager.begin(mode: .area, sink: .toClipboard, freezesScreen: true)
        let presenting = manager.presentTask
        manager.dismiss()
        await presenting?.value

        #expect(manager.panels.isEmpty)
        #expect(manager.controller.session.state == .idle)
    }
}
