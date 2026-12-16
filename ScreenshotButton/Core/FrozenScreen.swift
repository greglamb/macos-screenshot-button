import CoreGraphics

/// A still picture of one display, with the menus that were open at that
/// moment. Captures are cut out of the picture, so a menu that has closed
/// since is still in them. All rects are global Cocoa coordinates.
struct FrozenScreen: Sendable {
    let image: CGImage
    let displayFrame: CGRect
    let menus: [OpenMenu]

    /// The part of the picture that shows `region`, or nil when the region is
    /// not on this display.
    func picture(of region: CGRect) -> CGImage? {
        let visible = region.intersection(displayFrame)
        guard !visible.isEmpty else { return nil }
        let scaleX = CGFloat(image.width) / displayFrame.width
        let scaleY = CGFloat(image.height) / displayFrame.height
        let pixels = CGRect(
            x: (visible.minX - displayFrame.minX) * scaleX,
            y: (displayFrame.maxY - visible.maxY) * scaleY,
            width: visible.width * scaleX,
            height: visible.height * scaleY
        )
        return image.cropping(to: pixels.integral)
    }

    /// The window's frame, grown to include each open menu of the same app that
    /// touches it, directly or through another menu.
    func frame(of window: CapturedWindow) -> CGRect {
        var frame = window.frame
        var remaining = menus.filter { $0.ownerPID == window.ownerPID }
        // A drop-down often shares only an edge with its window, and
        // `intersects` is false for that. One point of slack covers it.
        while let index = remaining.firstIndex(where: {
            $0.frame.insetBy(dx: -1, dy: -1).intersects(frame)
        }) {
            frame = frame.union(remaining.remove(at: index).frame)
        }
        return frame
    }

    /// The window to capture for a click at `point`. A menu stands for the
    /// window it belongs to, or for itself when it touches none, like a menu
    /// bar menu above a small window. `windows` is in front-to-back order.
    func window(at point: CGPoint, in windows: [CapturedWindow]) -> CapturedWindow? {
        guard let menu = menus.first(where: { $0.frame.contains(point) }) else {
            return HitTesting.topmost(at: point, in: windows)
        }
        let owner = windows.first {
            $0.ownerPID == menu.ownerPID && frame(of: $0).contains(menu.frame)
        }
        return owner
            ?? CapturedWindow(
                id: kCGNullWindowID, frame: menu.frame, title: nil, ownerName: nil, ownerPID: menu.ownerPID)
    }
}
