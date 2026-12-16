import AppKit

/// Sees key-downs before any other app and keeps the ones `consume` accepts.
/// `NSEvent`'s global monitor can only observe. Needs Accessibility permission.
@MainActor
final class KeyEventTap {
    private let consume: @MainActor (UInt16, HotkeyModifiers) -> Bool
    // nonisolated(unsafe): set once in init; read outside the actor only from
    // deinit, as in HotkeyMonitor.
    nonisolated(unsafe) private var port: CFMachPort?
    nonisolated(unsafe) private var source: CFRunLoopSource?

    /// Nil when macOS refuses the tap.
    init?(consume: @escaping @MainActor (UInt16, HotkeyModifiers) -> Bool) {
        self.consume = consume
        let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(1) << CGEventType.keyDown.rawValue,
            callback: { _, type, event, userInfo in
                let passThrough = Unmanaged.passUnretained(event)
                guard let userInfo else { return passThrough }
                let tap = Unmanaged<KeyEventTap>.fromOpaque(userInfo).takeUnretainedValue()
                let keyCode = UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
                let modifiers = HotkeyModifiers(
                    eventFlags: NSEvent.ModifierFlags(rawValue: UInt(event.flags.rawValue)))
                // The source is on the main run loop, so this is the main thread.
                let consumed = MainActor.assumeIsolated {
                    tap.handle(type, keyCode: keyCode, modifiers: modifiers)
                }
                return consumed ? nil : passThrough
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )
        guard let port else { return nil }
        self.port = port
        source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }

    deinit {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let port { CFMachPortInvalidate(port) }
    }

    private func handle(_ type: CGEventType, keyCode: UInt16, modifiers: HotkeyModifiers) -> Bool {
        switch type {
        case .keyDown:
            return consume(keyCode, modifiers)
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // macOS turns a slow tap off for good unless it is enabled again.
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return false
        default:
            return false
        }
    }
}
