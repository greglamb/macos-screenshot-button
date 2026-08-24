import AppKit

extension HotkeyModifiers {
    /// Keeps only the four modifiers a shortcut can require. Caps Lock, Fn, the
    /// numeric-keypad flag and Help are dropped: Fn is a keyboard-layer shift on
    /// Apple keyboards (Fn+F12 is how a user produces F12 at all), and the rest
    /// are never a deliberate part of a shortcut.
    init(eventFlags: NSEvent.ModifierFlags) {
        var result: HotkeyModifiers = []
        if eventFlags.contains(.control) { result.insert(.control) }
        if eventFlags.contains(.option)  { result.insert(.option) }
        if eventFlags.contains(.shift)   { result.insert(.shift) }
        if eventFlags.contains(.command) { result.insert(.command) }
        self = result
    }
}
