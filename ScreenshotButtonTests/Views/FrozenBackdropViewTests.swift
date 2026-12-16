import AppKit
import Testing

@testable import ScreenshotButton

@MainActor
@Suite("FrozenBackdropView")
struct FrozenBackdropViewTests {
    private let overlay: OverlayView
    private let backdrop: FrozenBackdropView

    init() throws {
        let controller = CaptureController.live(notifier: FakeNotifying())
        let manager = OverlayManager(controller: controller, notifier: FakeNotifying(), show: { _ in })
        overlay = OverlayView(screen: try #require(NSScreen.main), manager: manager)
        backdrop = FrozenBackdropView(
            image: try TestImage.blue(width: 4, height: 4, redBlock: .zero), overlay: overlay)
        backdrop.layoutSubtreeIfNeeded()
    }

    @Test("The overlay covers the whole picture")
    func overlayFillsBackdrop() {
        #expect(overlay.frame == backdrop.bounds)
    }

    @Test("A click on the label reaches the overlay, so anything under it can be captured")
    func labelIsClickThrough() throws {
        let label = try #require(backdrop.subviews.last)
        #expect(label !== overlay)
        #expect(label.frame.isEmpty == false)
        #expect(backdrop.hitTest(CGPoint(x: label.frame.midX, y: label.frame.midY)) === overlay)
    }
}
