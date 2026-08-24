import Carbon.HIToolbox
import Testing

@testable import ScreenshotButton

@Suite("KeyCodeNaming")
struct KeyCodeNamingTests {
    @Test("Names printable keys by their US-layout character", arguments: [
        (UInt16(kVK_ANSI_A), "A"), (UInt16(kVK_ANSI_Z), "Z"),
        (UInt16(kVK_ANSI_0), "0"), (UInt16(kVK_ANSI_9), "9"),
        (UInt16(kVK_ANSI_Slash), "/"), (UInt16(kVK_ANSI_Comma), ","),
    ])
    func namesPrintableKeys(keyCode: UInt16, expected: String) {
        #expect(KeyCodeNaming.name(for: keyCode) == expected)
    }

    @Test("Names editing and navigation keys with their standard glyphs", arguments: [
        (UInt16(kVK_Space), "Space"), (UInt16(kVK_Return), "↩"), (UInt16(kVK_Tab), "⇥"),
        (UInt16(kVK_Delete), "⌫"), (UInt16(kVK_ForwardDelete), "⌦"), (UInt16(kVK_Escape), "⎋"),
        (UInt16(kVK_LeftArrow), "←"), (UInt16(kVK_RightArrow), "→"),
        (UInt16(kVK_UpArrow), "↑"), (UInt16(kVK_DownArrow), "↓"),
        (UInt16(kVK_Home), "↖"), (UInt16(kVK_End), "↘"),
        (UInt16(kVK_PageUp), "⇞"), (UInt16(kVK_PageDown), "⇟"),
    ])
    func namesNavigationKeys(keyCode: UInt16, expected: String) {
        #expect(KeyCodeNaming.name(for: keyCode) == expected)
    }

    @Test("Names function keys F1 through F20", arguments: 1...20)
    func namesFunctionKeys(number: Int) throws {
        let keyCode = try #require(KeyCodeNaming.functionKeyCode(number: number))
        #expect(KeyCodeNaming.name(for: keyCode) == "F\(number)")
    }

    @Test("An unmapped key code falls back to a printable placeholder")
    func unknownKeyCodeFallsBack() {
        #expect(KeyCodeNaming.name(for: 250) == "Key 250")
    }

    @Test("Only function keys may be bound without a modifier")
    func onlyFunctionKeysMayBeBare() {
        #expect(KeyCodeNaming.allowsBareBinding(UInt16(kVK_F5)))
        #expect(KeyCodeNaming.allowsBareBinding(UInt16(kVK_F13)))
        #expect(KeyCodeNaming.allowsBareBinding(UInt16(kVK_ANSI_A)) == false)
        #expect(KeyCodeNaming.allowsBareBinding(UInt16(kVK_Space)) == false)
        #expect(KeyCodeNaming.allowsBareBinding(UInt16(kVK_LeftArrow)) == false)
    }
}
