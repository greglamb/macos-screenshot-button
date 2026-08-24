import Carbon.HIToolbox    // for kVK_* key codes
import Foundation
import Testing

@testable import ScreenshotButton

@Suite("HotkeyBinding")
struct HotkeyBindingTests {
    @Test("init?(fKeyNumber:) maps 1...20 to the matching kVK_F* keyCode",
          arguments: [
            (1, UInt16(kVK_F1)),  (2, UInt16(kVK_F2)),  (3, UInt16(kVK_F3)),
            (4, UInt16(kVK_F4)),  (5, UInt16(kVK_F5)),  (6, UInt16(kVK_F6)),
            (7, UInt16(kVK_F7)),  (8, UInt16(kVK_F8)),  (9, UInt16(kVK_F9)),
            (10, UInt16(kVK_F10)),(11, UInt16(kVK_F11)),(12, UInt16(kVK_F12)),
            (13, UInt16(kVK_F13)),(14, UInt16(kVK_F14)),(15, UInt16(kVK_F15)),
            (16, UInt16(kVK_F16)),(17, UInt16(kVK_F17)),(18, UInt16(kVK_F18)),
            (19, UInt16(kVK_F19)),(20, UInt16(kVK_F20))
          ])
    func mapsFKeyNumberToKeyCode(number: Int, expected: UInt16) {
        let binding = HotkeyBinding(fKeyNumber: number)
        #expect(binding?.keyCode == expected)
        #expect(binding?.modifiers == [])
        #expect(binding?.label == "F\(number)")
    }

    @Test("init?(fKeyNumber:) returns nil for out-of-range values",
          arguments: [0, -1, 21, 100, Int.max, Int.min])
    func rejectsOutOfRange(number: Int) {
        #expect(HotkeyBinding(fKeyNumber: number) == nil)
    }

    @Test("Labels prefix the modifier symbols to the key name")
    func labelIncludesModifiers() {
        #expect(HotkeyBinding(keyCode: UInt16(kVK_ANSI_4), modifiers: [.command, .shift]).label == "⇧⌘4")
        #expect(HotkeyBinding(keyCode: UInt16(kVK_Space), modifiers: [.control]).label == "⌃Space")
    }

    @Test("Codable round-trip preserves key code and modifiers")
    func codableRoundTrip() throws {
        let original = HotkeyBinding(keyCode: UInt16(kVK_ANSI_S), modifiers: [.command, .option])
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(HotkeyBinding.self, from: data)
        #expect(decoded == original)
    }

    @Test("Decoding a pre-modifiers binding keeps working and yields no modifiers")
    func decodesLegacyBindingWithoutModifiers() throws {
        let legacy = Data(#"{"keyCode":96}"#.utf8)    // what v0.0.9 persisted for F5
        let decoded = try JSONDecoder().decode(HotkeyBinding.self, from: legacy)
        #expect(decoded == HotkeyBinding(fKeyNumber: 5))
    }

    @Test("matches() requires the exact modifier set, no more and no less")
    func matchesRequiresExactModifiers() {
        let binding = HotkeyBinding(keyCode: UInt16(kVK_ANSI_S), modifiers: [.command, .shift])
        #expect(binding.matches(keyCode: UInt16(kVK_ANSI_S), modifiers: [.command, .shift]))
        #expect(binding.matches(keyCode: UInt16(kVK_ANSI_S), modifiers: [.command]) == false)
        #expect(binding.matches(keyCode: UInt16(kVK_ANSI_S), modifiers: [.command, .shift, .option]) == false)
        #expect(binding.matches(keyCode: UInt16(kVK_ANSI_D), modifiers: [.command, .shift]) == false)
    }

    @Test("A bare function-key binding does not fire while a modifier is held")
    func bareBindingIgnoresModifiedPress() throws {
        let f5 = try #require(HotkeyBinding(fKeyNumber: 5))
        #expect(f5.matches(keyCode: UInt16(kVK_F5), modifiers: []))
        #expect(f5.matches(keyCode: UInt16(kVK_F5), modifiers: [.command]) == false)
    }
}
