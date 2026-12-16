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

    private func makeManager(
        windows: Result<[CapturedWindow], any Error & Sendable> = .success([]), menus: [OpenMenu] = []
    ) -> OverlayManager {
        let controller = CaptureController(
            enumerator: FakeSCShareableContent(result: windows, menus: menus),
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

    /// A still picture at one pixel per point, so cut sizes read as points. It
    /// is red in `region` (global Cocoa space) and blue everywhere else.
    private func useScreenSizedPicture(redIn region: CGRect = .zero) async throws {
        let block = region.isEmpty ? .zero : CGRect(
            x: region.minX - screen.frame.minX, y: screen.frame.maxY - region.maxY,
            width: region.width, height: region.height)
        let picture = try TestImage.blue(
            width: Int(screen.frame.width), height: Int(screen.frame.height), redBlock: block)
        await screenshots.setResult(.success(picture))
    }

    private func deliveredColors() throws -> [TestImage.Pixel] {
        let image = try #require(pasteboard.writtenImages.first)
        return try TestImage.colors(in: try #require(image.cgImage(forProposedRect: nil, context: nil, hints: nil)))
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
        let area = onScreen(10, 20, 30, 40)
        try await useScreenSizedPicture(redIn: area)
        let manager = makeManager()
        manager.begin(mode: .area, sink: .toClipboard, freezesScreen: true)
        await manager.presentTask?.value

        manager.didCompleteArea(
            from: area.origin, to: CGPoint(x: area.maxX, y: area.maxY), on: try overlay(of: manager))
        await manager.deliveryTask?.value

        #expect(pasteboard.writtenImages.map(\.size) == [CGSize(width: 30, height: 40)])
        #expect(try deliveredColors() == [.red])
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
        try await useScreenSizedPicture(redIn: onScreen(10, 10, 130, 50))
        let window = CapturedWindow(
            id: 1, frame: try quartz(onScreen(10, 10, 100, 50)), title: "Doc", ownerName: "App", ownerPID: 7)
        let menu = OpenMenu(frame: try quartz(onScreen(110, 20, 30, 20)), ownerPID: 7)
        let manager = makeManager(windows: .success([window]), menus: [menu])
        manager.begin(mode: .window, sink: .toClipboard, freezesScreen: true)
        await manager.presentTask?.value

        let point = onScreen(120, 30, 0, 0).origin
        manager.didClickWindow(at: point, on: try overlay(of: manager))
        await manager.deliveryTask?.value

        #expect(pasteboard.writtenImages.map(\.size) == [CGSize(width: 130, height: 50)])
        #expect(try deliveredColors() == [.red])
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
        // A real denial fails the picture and the window list alike.
        await screenshots.setResult(.failure(SCStreamError(.userDeclined)))
        let manager = makeManager(windows: .failure(SCStreamError(.userDeclined)))
        manager.begin(mode: .area, sink: .toClipboard, freezesScreen: true)
        await manager.presentTask?.value

        #expect(notifier.permissionDeniedKinds == [.screenRecording])
        #expect(notifier.posts.isEmpty)
        #expect(manager.controller.session.state == .idle)
    }

    @Test("A menu bar capture replaces a frozen one, because the menu bar stays usable", .timeLimit(.minutes(1)))
    func liveCaptureReplacesFrozen() async throws {
        try await useScreenSizedPicture()
        let manager = makeManager()
        manager.begin(mode: .area, sink: .toClipboard, freezesScreen: true)
        await manager.presentTask?.value

        manager.begin(mode: .window, sink: .toPreview)
        await manager.presentTask?.value

        #expect(manager.controller.session.mode == .window)
        #expect(manager.panels.count == NSScreen.screens.count)
        #expect(manager.panels.allSatisfy { $0.contentView is OverlayView })
        manager.dismiss()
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
