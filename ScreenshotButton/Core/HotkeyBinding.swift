import Foundation

/// A global shortcut: one physical key plus the modifiers that must be held.
///
/// Matching is by key code, so the shortcut follows the physical key across
/// keyboard layouts. An empty `modifiers` set means the key fires bare, which
/// `HotkeyRecording` only allows for function keys.
struct HotkeyBinding: Sendable, Hashable, Codable {
    let keyCode: UInt16
    let modifiers: HotkeyModifiers

    init(keyCode: UInt16, modifiers: HotkeyModifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    init?(fKeyNumber: Int) {
        guard let code = KeyCodeNaming.functionKeyCode(number: fKeyNumber) else { return nil }
        self.init(keyCode: code, modifiers: [])
    }

    var label: String { modifiers.symbols + KeyCodeNaming.name(for: keyCode) }

    /// Exact match, both ways: every required modifier must be down and no
    /// other one may be. Without the second half, a binding on F5 would also
    /// fire on ⌘F5, stealing another app's shortcut.
    func matches(keyCode: UInt16, modifiers: HotkeyModifiers) -> Bool {
        self.keyCode == keyCode && self.modifiers == modifiers
    }

    // Hand-written so bindings persisted before modifiers existed still decode
    // (they are bare `{"keyCode": N}`) instead of throwing and silently
    // unbinding the user's hotkey on upgrade.
    private enum CodingKeys: String, CodingKey {
        case keyCode
        case modifiers
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        keyCode = try container.decode(UInt16.self, forKey: .keyCode)
        modifiers = try container.decodeIfPresent(HotkeyModifiers.self, forKey: .modifiers) ?? []
    }
}
