import AppKit
import os

/// Sees key-downs before any other app and keeps the ones `consume` accepts.
/// `NSEvent`'s global monitor can only observe. Needs Accessibility permission.
///
/// macOS holds each key press, in every app, until the tap answers. The tap
/// therefore has its own thread: a busy main thread must not delay typing.
final class KeyEventTap: Sendable {
    private let worker: Worker

    /// Nil when macOS refuses the tap. `consume` runs on the tap's thread.
    init?(consume: @escaping @Sendable (UInt16, HotkeyModifiers) -> Bool) {
        let worker = Worker(consume: consume)
        guard worker.start() else { return nil }
        self.worker = worker
    }

    deinit { worker.stop() }
}

/// The tap's thread holds a strong reference until its run loop ends, so the
/// callback's unretained pointer is always valid.
private final class Worker: Sendable {
    private struct State {
        var port: CFMachPort?
        var runLoop: CFRunLoop?
    }

    private let consume: @Sendable (UInt16, HotkeyModifiers) -> Bool
    private let state = OSAllocatedUnfairLock(uncheckedState: State())

    init(consume: @escaping @Sendable (UInt16, HotkeyModifiers) -> Bool) {
        self.consume = consume
    }

    func start() -> Bool {
        let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: CGEventMask(1) << CGEventType.keyDown.rawValue,
            callback: { _, type, event, userInfo in
                let passThrough = Unmanaged.passUnretained(event)
                guard let userInfo else { return passThrough }
                let worker = Unmanaged<Worker>.fromOpaque(userInfo).takeUnretainedValue()
                return worker.handle(type, event) ? nil : passThrough
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        )
        guard let port else { return false }
        state.withLockUnchecked { $0.port = port }

        let thread = Thread { self.run() }
        thread.name = "dev.greglamb.ScreenshotButton.key-tap"
        thread.qualityOfService = .userInteractive
        thread.start()
        return true
    }

    /// Ends the run loop, and with it the thread. If the thread has not reached
    /// its run loop yet, the invalid port leaves it nothing to wait for.
    func stop() {
        let runLoop = state.withLockUnchecked { state in
            if let port = state.port { CFMachPortInvalidate(port) }
            state.port = nil
            return state.runLoop
        }
        if let runLoop { CFRunLoopStop(runLoop) }
    }

    private func run() {
        let port = state.withLockUnchecked { state in
            state.runLoop = CFRunLoopGetCurrent()
            return state.port
        }
        guard let port, let source = CFMachPortCreateRunLoopSource(nil, port, 0) else { return }
        CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        CFRunLoopRun()
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .keyDown:
            return consume(
                UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode)),
                HotkeyModifiers(eventFlags: NSEvent.ModifierFlags(rawValue: UInt(event.flags.rawValue))))
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // macOS turns a slow tap off for good unless it is enabled again.
            // Without the permission, leave it off: it could only hold up input.
            if AXIsProcessTrusted() {
                state.withLockUnchecked { state in
                    if let port = state.port { CGEvent.tapEnable(tap: port, enable: true) }
                }
            }
            return false
        default:
            return false
        }
    }
}
