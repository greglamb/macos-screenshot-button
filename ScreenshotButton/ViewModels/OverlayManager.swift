import AppKit
import CoreGraphics
import ScreenCaptureKit
import os

private let overlayLog = Logger(subsystem: "dev.greglamb.ScreenshotButton", category: "overlay")

@MainActor
final class OverlayManager {
    let controller: CaptureController
    let notifier: any Notifying
    private(set) var panels: [OverlayPanel] = []
    private(set) var views: [OverlayView] = []
    private var windows: [CapturedWindow] = []
    /// Set while the overlay shows a still picture instead of the live screen.
    private var frozen: FrozenScreen?
    private(set) var presentTask: Task<Void, Never>?
    private(set) var deliveryTask: Task<Void, Never>?
    private let show: @MainActor (OverlayPanel) -> Void

    var mode: CaptureMode { controller.session.mode }

    /// `show` puts a panel on screen; tests replace it.
    init(
        controller: CaptureController,
        notifier: any Notifying,
        show: @escaping @MainActor (OverlayPanel) -> Void = { $0.makeKeyAndOrderFront(nil) }
    ) {
        self.controller = controller
        self.notifier = notifier
        self.show = show
    }

    /// Begins a capture session: starts the controller, presents per-screen
    /// overlays, and enumerates windows. Cancellable via `dismiss()`.
    ///
    /// With `freezesScreen`, it first takes a picture of the display under the
    /// pointer and covers only that display. Nothing of ours may appear before
    /// the picture is taken: the overlay closes any open menu.
    func begin(mode: CaptureMode, sink: SinkKind, freezesScreen: Bool = false) {
        // A frozen display leaves the menu bar of the others usable, so a live
        // capture can start from there. It replaces the frozen one.
        if !freezesScreen, frozen != nil, !panels.isEmpty { dismiss() }
        guard controller.session.state == .idle else { return }
        controller.start(mode: mode, sink: sink)
        let screenToFreeze = freezesScreen ? screenUnderPointer() : nil
        let menus = freezesScreen ? controller.openMenus() : []
        presentTask = Task { [weak self] in
            if let screenToFreeze {
                await self?.freeze(screenToFreeze, menus: menus)
            }
            await self?.present()
        }
    }

    private func screenUnderPointer() -> NSScreen? {
        let screens = NSScreen.screens
        let index = HitTesting.screenIndex(at: NSEvent.mouseLocation, in: screens.map(\.frame))
        return index.map { screens[$0] } ?? NSScreen.main
    }

    /// Takes the still picture. On failure the session is over, so `present()`
    /// has nothing to do.
    private func freeze(_ screen: NSScreen, menus: [OpenMenu]) async {
        let image = await controller.pictureOrHandle(
            displayID: screen.displayID, notifier: notifier
        ) { [notifier] in
            notifier.postPermissionDenied(kind: .screenRecording)
        }
        guard let image else {
            controller.cancel()
            return
        }
        let primaryHeight = primaryDisplayHeight()
        frozen = FrozenScreen(
            image: image,
            displayFrame: screen.frame,
            menus: menus.map {
                OpenMenu(
                    frame: ScreenCoordinates.flipY(rect: $0.frame, referenceHeight: primaryHeight),
                    ownerPID: $0.ownerPID)
            })
    }

    private func present() async {
        guard controller.session.state == .capturing else {
            tearDown()
            return
        }
        let fetched = await controller.enumerateWindowsOrHandle(notifier: notifier) { [notifier] in
            notifier.postPermissionDenied(kind: .screenRecording)
        }
        // Re-check state — user may have hit Esc on the menu while we awaited.
        guard controller.session.state == .capturing, let fetched else {
            tearDown()
            controller.cancel()
            return
        }
        // SCK returns frames in Quartz coords (top-left origin). The rest of
        // the app uses Cocoa (bottom-left origin from the primary display).
        // Flip Y once here so hit-testing, highlight drawing, and area rects
        // all live in the same space.
        let primaryHeight = primaryDisplayHeight()
        windows = fetched.map { w in
            CapturedWindow(
                id: w.id,
                frame: ScreenCoordinates.flipY(rect: w.frame, referenceHeight: primaryHeight),
                title: w.title,
                ownerName: w.ownerName,
                ownerPID: w.ownerPID
            )
        }
        // A frozen capture leaves the other displays live and uncovered.
        let screens = NSScreen.screens.filter { frozen == nil || $0.frame == frozen?.displayFrame }
        for screen in screens {
            let panel = OverlayPanel(screen: screen)
            let view = OverlayView(screen: screen, manager: self)
            if let frozen {
                panel.contentView = FrozenBackdropView(image: frozen.image, overlay: view)
            } else {
                panel.contentView = view
            }
            panels.append(panel)
            views.append(view)
            show(panel)
            // The backdrop, not the overlay, is the content view when frozen.
            if frozen != nil { panel.makeFirstResponder(view) }
        }
        // The frozen display can be unplugged while its picture is taken.
        guard !views.isEmpty else {
            dismiss()
            return
        }
        refreshHover()
    }

    /// The pointer is on a frozen display. A click on a live display, or ⌘Tab,
    /// gives another app the keyboard; take it back so Esc and Space work.
    func reclaimKeyboard(for view: OverlayView) {
        guard frozen != nil, view.window?.isKeyWindow == false else { return }
        view.window?.makeKey()
    }

    func didMove(to point: CGPoint, on view: OverlayView) {
        switch mode {
        case .window:
            let target = window(at: point)
            let frame = target.map { frozen?.frame(of: $0) ?? $0.frame }
            views.forEach { $0.updateHoveredFrame(frame) }
        case .fullScreen:
            // One overlay per display, so the display under the pointer is the
            // one whose overlay reported the move. Highlighting every overlay
            // would light up all monitors at once.
            views.forEach { $0.updateHoveredFrame($0 === view ? $0.screen.frame : nil) }
        case .area:
            views.forEach { $0.updateHoveredFrame(nil) }
        }
    }

    /// Recompute the highlight from where the pointer is right now. Mouse-moved
    /// events only arrive on movement, so presenting the overlays and switching
    /// mode with Space have to seed it themselves — otherwise nothing is
    /// highlighted until the user jiggles the mouse.
    private func refreshHover() {
        let location = NSEvent.mouseLocation
        guard let index = HitTesting.screenIndex(at: location, in: views.map(\.screen.frame)) else {
            views.forEach { $0.updateHoveredFrame(nil) }
            return
        }
        didMove(to: location, on: views[index])
    }

    private func window(at point: CGPoint) -> CapturedWindow? {
        if let frozen { return frozen.window(at: point, in: windows) }
        return HitTesting.topmost(at: point, in: windows)
    }

    func didClickWindow(at point: CGPoint, on view: OverlayView) {
        guard let target = window(at: point) else {
            dismiss()
            return
        }
        if let frozen {
            deliverCut(frozen.frame(of: target), of: frozen)
            return
        }
        deliver { controller in try await controller.commitWindow(target) }
    }

    /// Full-screen mode: any click picks the display the overlay sits on.
    func didClickFullScreen(on view: OverlayView) {
        if let frozen {
            deliverCut(frozen.displayFrame, of: frozen)
            return
        }
        let displayID = view.screen.displayID
        deliver { controller in try await controller.commitFullScreen(displayID: displayID) }
    }

    func didCompleteArea(from start: CGPoint, to end: CGPoint, on view: OverlayView) {
        let rect = AreaGeometry.rectangle(from: start, to: end)
        if AreaGeometry.isCancel(rect) {
            dismiss()
            return
        }
        if let frozen {
            deliverCut(rect, of: frozen)
            return
        }
        let displayID = view.screen.displayID
        // Local Cocoa rect (bottom-left origin within the screen).
        let localCocoa = CGRect(
            x: rect.origin.x - view.screen.frame.origin.x,
            y: rect.origin.y - view.screen.frame.origin.y,
            width: rect.width, height: rect.height
        )
        // SCStreamConfiguration.sourceRect expects display-local Quartz coords
        // (top-left origin). Flip Y around *this display's* height.
        let localQuartz = ScreenCoordinates.flipY(
            rect: localCocoa,
            referenceHeight: view.screen.frame.height
        )
        deliver { controller in try await controller.commitArea(localQuartz, displayID: displayID) }
    }

    private func deliverCut(_ region: CGRect, of frozen: FrozenScreen) {
        guard let picture = frozen.picture(of: region) else {
            dismiss()
            return
        }
        deliver { controller in try await controller.commitPicture(picture) }
    }

    /// Tears the overlays down, then runs `commit` on a fresh task. The
    /// teardown-before-task ordering matters: it gives the window server a
    /// runloop turn to hide our panels before ScreenCaptureKit reads the
    /// screen, so the overlay tint never lands in the capture.
    private func deliver(
        _ commit: @escaping @MainActor (CaptureController) async throws -> Void
    ) {
        tearDown()
        deliveryTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await commit(self.controller)
            } catch is CancellationError {
                self.controller.cancel()
            } catch let error as SCStreamError where error.code == .userDeclined {
                self.notifier.postPermissionDenied(kind: .screenRecording)
                self.controller.cancel()
            } catch {
                self.notifier.post(title: "Capture failed", body: "Please try again.")
                self.controller.cancel()
            }
        }
    }

    func didPressEscape() {
        dismiss()
    }

    func didPressSpace() {
        controller.session.toggle()
        refreshHover()
        views.forEach { $0.setNeedsDisplay($0.bounds) }
    }

    /// User-initiated cancel (Esc, click-empty-area, etc.). Tears down UI,
    /// cancels in-flight tasks, and resets the session.
    func dismiss() {
        tearDown()
        presentTask?.cancel()
        presentTask = nil
        deliveryTask?.cancel()
        deliveryTask = nil
        controller.cancel()
    }

    private func tearDown() {
        panels.forEach { $0.orderOut(nil) }
        panels.removeAll()
        views.removeAll()
        windows.removeAll()
        frozen = nil
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        if let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber {
            return number.uint32Value
        }
        overlayLog.error("NSScreen missing NSScreenNumber; falling back to CGMainDisplayID()")
        return CGMainDisplayID()
    }
}

/// Height of the primary display (the one whose Cocoa origin is `(0, 0)`).
/// Used to flip global Quartz <-> Cocoa Y. Falls back to the main display's
/// pixel height if no primary is found, which on a single-display setup is
/// the same value.
@MainActor
private func primaryDisplayHeight() -> CGFloat {
    if let primary = NSScreen.screens.first(where: { $0.frame.origin == .zero }) {
        return primary.frame.height
    }
    overlayLog.error("No primary NSScreen at origin (0,0); falling back to main display height")
    return NSScreen.main?.frame.height ?? 0
}
