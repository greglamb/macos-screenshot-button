import CoreGraphics
import Foundation
import Testing

@testable import ScreenshotButton

@Suite("WindowEnumerator")
struct WindowEnumeratorTests {
    private static let menuLevel = Int(CGWindowLevelForKey(.popUpMenuWindow))

    private static let frame = CGRect(x: 5, y: 6, width: 70, height: 80)

    /// NSNumber values, as in the list the window server returns.
    private func info(layer: Int) -> [String: Any] {
        [
            kCGWindowLayer as String: NSNumber(value: layer),
            kCGWindowOwnerPID as String: NSNumber(value: 42),
            kCGWindowBounds as String: Self.frame.dictionaryRepresentation,
        ]
    }

    @Test("Menu windows are returned with their frame and owner")
    func returnsMenus() {
        let menus = WindowEnumerator.menus(in: [info(layer: Self.menuLevel)])
        #expect(menus == [OpenMenu(frame: Self.frame, ownerPID: 42)])
    }

    @Test("Windows at any other level are not menus", arguments: [0, 3, 24, 25, 1000])
    func ignoresOtherLevels(layer: Int) {
        #expect(WindowEnumerator.menus(in: [info(layer: layer)]).isEmpty)
    }

    @Test("Entries without bounds or owner are skipped")
    func skipsIncompleteEntries() {
        #expect(WindowEnumerator.menus(in: [[kCGWindowLayer as String: NSNumber(value: Self.menuLevel)]]).isEmpty)
    }
}
