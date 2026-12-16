import AppKit
import Testing
import os

@testable import ScreenshotButton

/// Posts real key events, so it runs only where the test host has Accessibility
/// permission; CI skips it. The key codes belong to no key (127 does: it is the
/// power key), and a second tap behind the one under test keeps them from
/// reaching any app.
@Suite("KeyEventTap", .enabled(if: AXIsProcessTrusted()), .serialized)
struct KeyEventTapTests {
    private static let shortcut: UInt16 = 128
    private static let otherKey: UInt16 = 129

    /// Key codes that got past the tap under test.
    private let passed = OSAllocatedUnfairLock(initialState: [UInt16]())
    private let backstop: KeyEventTap

    init() throws {
        // A new tap goes in front, so the one created first sees events last.
        let last = KeyEventTap { [passed] keyCode, _ in
            guard keyCode == Self.shortcut || keyCode == Self.otherKey else { return false }
            passed.withLock { $0.append(keyCode) }
            return true
        }
        backstop = try #require(last)
    }

    private static func post(_ keyCode: UInt16, _ flags: CGEventFlags = []) throws {
        let event = try #require(CGEvent(keyboardEventSource: nil, virtualKey: keyCode, keyDown: true))
        event.flags = flags
        event.post(tap: .cgSessionEventTap)
    }

    private func waitUntilPassed(count: Int) async throws -> [UInt16] {
        for _ in 0..<100 where passed.withLock({ $0.count }) < count {
            try await Task.sleep(for: .milliseconds(20))
        }
        return passed.withLock { $0 }
    }

    @Test("Only the accepted key and modifiers are kept from other apps", .timeLimit(.minutes(1)))
    func consumesOnlyTheShortcut() async throws {
        let tap = KeyEventTap { keyCode, modifiers in
            keyCode == Self.shortcut && modifiers == [.command, .shift]
        }
        #expect(tap != nil)
        try Self.post(Self.shortcut, [.maskCommand, .maskShift])
        try Self.post(Self.shortcut, [.maskCommand])
        try Self.post(Self.otherKey, [.maskCommand, .maskShift])

        #expect(try await waitUntilPassed(count: 2) == [Self.shortcut, Self.otherKey])
        withExtendedLifetime(tap) {}
    }

    @Test("A released tap stops consuming", .timeLimit(.minutes(1)))
    func releasedTapStops() async throws {
        var tap = KeyEventTap { keyCode, _ in keyCode == Self.shortcut }
        #expect(tap != nil)
        tap = nil

        try Self.post(Self.shortcut)

        #expect(try await waitUntilPassed(count: 1) == [Self.shortcut])
    }

    @Test("A blocked main thread does not hold up key presses", .timeLimit(.minutes(1)))
    @MainActor
    func answersWhileMainThreadIsBusy() throws {
        let seen = DispatchSemaphore(value: 0)
        let tap = KeyEventTap { keyCode, _ in
            guard keyCode == Self.shortcut else { return false }
            seen.signal()
            return true
        }
        #expect(tap != nil)
        try Self.post(Self.shortcut)
        // Blocks the main thread; the answer has to come from the tap's own.
        #expect(seen.wait(timeout: .now() + 0.5) == .success)
        withExtendedLifetime(tap) {}
    }
}
