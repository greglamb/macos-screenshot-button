import AppKit

extension NSWindow {
    /// Whether this is the SwiftUI Settings window, the app's only titled
    /// window that is not a panel. Menus have untitled windows, and the folder
    /// picker is a panel; both close while Settings stays open.
    var isSettingsWindow: Bool {
        !(self is NSPanel) && styleMask.contains(.titled)
    }
}
