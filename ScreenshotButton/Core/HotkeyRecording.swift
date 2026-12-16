import Carbon.HIToolbox

/// What a single key press during recording means.
enum HotkeyRecordingOutcome: Sendable, Equatable {
    case captured(HotkeyBinding)
    /// Esc pressed alone — leave the existing binding as it was.
    case cancelled
    /// Delete pressed alone — unbind the hotkey.
    case cleared
    /// A typing key pressed with no modifier; binding it would start a capture
    /// on every press of that key, so the recorder keeps listening instead.
    case needsModifier
}

/// The decision layer of the shortcut recorder, kept free of AppKit so the
/// rules are testable without synthesizing events.
enum HotkeyRecording {
    static func outcome(keyCode: UInt16, modifiers: HotkeyModifiers) -> HotkeyRecordingOutcome {
        if modifiers.isEmpty {
            switch Int(keyCode) {
            case kVK_Escape: return .cancelled
            case kVK_Delete, kVK_ForwardDelete: return .cleared
            default: break
            }
            guard KeyCodeNaming.allowsBareBinding(keyCode) else { return .needsModifier }
        }
        return .captured(HotkeyBinding(keyCode: keyCode, modifiers: modifiers))
    }
}
