import AppKit
import ApplicationServices
import os

private let hotkeyLog = Logger(subsystem: "dev.greglamb.ScreenshotButton", category: "hotkey")

/// Returns true when Accessibility is granted, triggering the system prompt on
/// the first call. The string `"AXTrustedCheckOptionPrompt"` is the stable
/// value of `kAXTrustedCheckOptionPrompt` (verified via AXUIElement.h); using
/// the literal avoids touching the C global, which Swift 6 strict concurrency
/// treats as shared mutable state because it is typed as `var CFStringRef` in
/// the C header.
private nonisolated func axIsTrustedWithPrompt() -> Bool {
    let options: CFDictionary = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
    return AXIsProcessTrustedWithOptions(options)
}

@MainActor
final class HotkeyMonitor: HotkeyMonitoring {
    // nonisolated(unsafe): mutated only on @MainActor (in apply(binding:));
    // accessed outside the actor only from deinit, where NSEvent.removeMonitor
    // is safe to call from any context. The MainActor reads inside apply are
    // not the reason for the escape hatch.
    nonisolated(unsafe) private var token: Any?
    private var tap: KeyEventTap?
    private var currentBinding: HotkeyBinding?
    private let onFire: @MainActor () -> Void

    init(onFire: @escaping @MainActor () -> Void) {
        self.onFire = onFire
    }

    deinit {
        if let token { NSEvent.removeMonitor(token) }
    }

    func apply(binding: HotkeyBinding?, consumesKey: Bool) -> ApplyOutcome {
        // Always remove any existing monitor first.
        if let existing = token {
            NSEvent.removeMonitor(existing)
            token = nil
        }
        tap = nil
        currentBinding = binding

        guard let binding else {
            hotkeyLog.info("hotkey cleared")
            return .applied
        }

        // Probe Accessibility permission. NSEvent.addGlobalMonitorForEvents
        // for keyboard events requires Accessibility per Apple's docs:
        // "Key-related events may only be monitored if accessibility is
        // enabled or if your application is trusted for accessibility access."
        // Setting kAXTrustedCheckOptionPrompt = true shows the system prompt
        // (non-blocking) on first call when the app is not yet trusted; the
        // user must then add the app via System Settings → Privacy &
        // Security → Accessibility. Subsequent apply() calls succeed once
        // granted.
        guard axIsTrustedWithPrompt() else {
            hotkeyLog.info("Accessibility denied")
            return .permissionDenied
        }

        let label = binding.label
        if consumesKey {
            tap = KeyEventTap { [weak self] keyCode, modifiers in
                // Our own windows keep the key, as they do with the global
                // monitor: the Settings recorder may be listening for it.
                // NSRunningApplication, because this is not the main thread.
                guard binding.matches(keyCode: keyCode, modifiers: modifiers),
                    !NSRunningApplication.current.isActive
                else { return false }
                Task { @MainActor [weak self] in self?.fire() }
                return true
            }
            if tap != nil {
                hotkeyLog.info("registered consuming hotkey \(label, privacy: .public)")
                return .applied
            }
            hotkeyLog.error("event tap refused; falling back to the observing monitor")
        }
        token = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return }
            // HotkeyModifiers(eventFlags:) keeps only Cmd/Opt/Ctrl/Shift. Fn is
            // a keyboard-layer shift on default Apple keyboards (Fn+F12 is how
            // the user produces F12 keyDown when F-keys are mapped to media);
            // CapsLock, NumericPad and Help are never a deliberate part of a
            // shortcut. Matching is exact on what remains.
            guard binding.matches(
                keyCode: event.keyCode,
                modifiers: HotkeyModifiers(eventFlags: event.modifierFlags)
            ) else { return }
            // The closure is invoked off-main from NSEvent's machinery;
            // hop to @MainActor before calling onFire (Swift 6 strict
            // concurrency).
            Task { @MainActor [weak self] in self?.fire() }
        }
        hotkeyLog.info("registered hotkey \(label, privacy: .public)")
        return .applied
    }

    private func fire() {
        hotkeyLog.info("hotkey fired")
        onFire()
    }
}
