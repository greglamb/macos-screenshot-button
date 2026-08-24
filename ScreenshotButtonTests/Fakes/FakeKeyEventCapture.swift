import Foundation

@testable import ScreenshotButton

@MainActor
final class FakeKeyEventCapture: KeyEventCapturing {
    private(set) var isCapturing = false
    private(set) var startCount = 0
    private(set) var stopCount = 0
    private var handler: (@MainActor (UInt16, HotkeyModifiers) -> Void)?

    func start(handler: @escaping @MainActor (UInt16, HotkeyModifiers) -> Void) {
        isCapturing = true
        startCount += 1
        self.handler = handler
    }

    func stop() {
        isCapturing = false
        stopCount += 1
        handler = nil
    }

    /// Simulate the user pressing a key while the recorder is listening.
    func send(keyCode: UInt16, modifiers: HotkeyModifiers) {
        handler?(keyCode, modifiers)
    }
}
