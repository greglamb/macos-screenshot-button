import Foundation
import Testing

@testable import ScreenshotButton

@Suite("HotkeyAction")
struct HotkeyActionTests {
    @Test("Default action is Area to Clipboard (pre-existing hotkey behavior)")
    func defaultActionIsAreaToClipboard() {
        #expect(HotkeyAction.defaultAction == HotkeyAction(mode: .area, sink: .toClipboard))
    }

    @Test("all lists the nine actions grouped by sink, window then area then full screen")
    func allActionsOrderedLikeTheMenu() {
        #expect(HotkeyAction.all == [
            HotkeyAction(mode: .window, sink: .toPreview),
            HotkeyAction(mode: .area, sink: .toPreview),
            HotkeyAction(mode: .fullScreen, sink: .toPreview),
            HotkeyAction(mode: .window, sink: .toClipboard),
            HotkeyAction(mode: .area, sink: .toClipboard),
            HotkeyAction(mode: .fullScreen, sink: .toClipboard),
            HotkeyAction(mode: .window, sink: .toFolder),
            HotkeyAction(mode: .area, sink: .toFolder),
            HotkeyAction(mode: .fullScreen, sink: .toFolder),
        ])
    }

    @Test(
        "Labels read 'Mode to Destination'",
        arguments: zip(HotkeyAction.all, [
            "Window to Preview", "Area to Preview", "Full Screen to Preview",
            "Window to Clipboard", "Area to Clipboard", "Full Screen to Clipboard",
            "Window to Folder", "Area to Folder", "Full Screen to Folder",
        ]))
    func labelReadsModeToDestination(action: HotkeyAction, expected: String) {
        #expect(action.label == expected)
    }

    @Test("Codable round-trip preserves every action", arguments: HotkeyAction.all)
    func codableRoundTrip(action: HotkeyAction) throws {
        let data = try JSONEncoder().encode(action)
        let decoded = try JSONDecoder().decode(HotkeyAction.self, from: data)
        #expect(decoded == action)
    }
}
