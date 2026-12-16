import CoreGraphics

/// One menu window that was open when the screen was frozen. Submenus are
/// windows of their own.
struct OpenMenu: Equatable, Sendable {
    /// Global Cocoa coordinates, like `CapturedWindow.frame`.
    let frame: CGRect
    let ownerPID: pid_t
}
