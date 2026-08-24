/// The four modifier keys a global shortcut can require.
///
/// Deliberately not `NSEvent.ModifierFlags`: this is a persisted value that
/// travels through `Core`, and AppKit's set also carries state we never want to
/// match on (Caps Lock, Fn, numeric keypad). Bridging lives in
/// `HotkeyModifiers+NSEvent.swift`.
struct HotkeyModifiers: OptionSet, Sendable, Hashable, Codable {
    let rawValue: UInt8

    init(rawValue: UInt8) { self.rawValue = rawValue }

    static let control = HotkeyModifiers(rawValue: 1 << 0)
    static let option  = HotkeyModifiers(rawValue: 1 << 1)
    static let shift   = HotkeyModifiers(rawValue: 1 << 2)
    static let command = HotkeyModifiers(rawValue: 1 << 3)

    /// Glyphs in the order Apple prints them on menus: ⌃⌥⇧⌘.
    var symbols: String {
        var out = ""
        if contains(.control) { out += "⌃" }
        if contains(.option)  { out += "⌥" }
        if contains(.shift)   { out += "⇧" }
        if contains(.command) { out += "⌘" }
        return out
    }
}
