import AppKit
import Foundation
import Testing

@testable import ScreenshotButton

@Suite("HotkeyModifiers")
struct HotkeyModifiersTests {
    @Test("Symbols render in Apple's canonical order, control first and command last")
    func symbolsUseCanonicalOrder() {
        #expect(HotkeyModifiers([.command, .control, .shift, .option]).symbols == "⌃⌥⇧⌘")
        #expect(HotkeyModifiers([.command]).symbols == "⌘")
        #expect(HotkeyModifiers([]).symbols == "")
    }

    @Test("Built from an NSEvent flag set, keeping only the four real modifiers")
    func builtFromEventFlags() {
        let flags: NSEvent.ModifierFlags = [.command, .shift, .capsLock, .function, .numericPad]
        #expect(HotkeyModifiers(eventFlags: flags) == [.command, .shift])
    }

    @Test("Codable round-trip preserves the set")
    func codableRoundTrip() throws {
        let original = HotkeyModifiers([.control, .option])
        let data = try JSONEncoder().encode(original)
        #expect(try JSONDecoder().decode(HotkeyModifiers.self, from: data) == original)
    }
}
