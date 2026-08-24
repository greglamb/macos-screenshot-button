import AppKit

@MainActor
final class SystemKeyEventCapture: KeyEventCapturing {
    // nonisolated(unsafe): mutated only on @MainActor (start/stop); read
    // outside the actor only from deinit, where NSEvent.removeMonitor is
    // safe to call from any context. Mirrors HotkeyMonitor.token.
    nonisolated(unsafe) private var token: Any?

    deinit {
        // NSEvent.removeMonitor is safe from any context.
        if let token { NSEvent.removeMonitor(token) }
    }

    func start(handler: @escaping @MainActor (UInt16, HotkeyModifiers) -> Void) {
        stop()
        token = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let keyCode = event.keyCode
            let modifiers = HotkeyModifiers(eventFlags: event.modifierFlags)
            MainActor.assumeIsolated { handler(keyCode, modifiers) }
            // Returning nil swallows the event, so the keystroke being recorded
            // never reaches the Settings window (no beep, no stray ⌘W).
            return nil
        }
    }

    func stop() {
        if let token { NSEvent.removeMonitor(token) }
        token = nil
    }
}
