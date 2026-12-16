import Foundation

protocol SCShareableContentProviding: Sendable {
    func shareableContent() async throws -> [CapturedWindow]

    /// The menus that are open right now. Like the windows, their frames are in
    /// global Quartz coordinates until `OverlayManager` flips them.
    func openMenus() -> [OpenMenu]
}
