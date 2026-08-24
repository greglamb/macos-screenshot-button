import Carbon.HIToolbox
import Foundation
import Testing

@testable import ScreenshotButton

@MainActor
@Suite("HotkeySettingsViewModel — recording")
struct HotkeyRecordingViewModelTests {
    private static func makeVM(
        capture: FakeKeyEventCapture,
        monitor: FakeHotkeyMonitor = FakeHotkeyMonitor()
    ) -> HotkeySettingsViewModel {
        HotkeySettingsViewModel(
            monitor: monitor,
            defaults: UserDefaults(suiteName: UUID().uuidString)!,
            opener: FakeURLOpener(),
            notifier: FakeNotifying(),
            keyCapture: capture
        )
    }

    @Test("beginRecording() starts listening for key presses")
    func beginRecordingStartsCapture() {
        let capture = FakeKeyEventCapture()
        let vm = Self.makeVM(capture: capture)

        vm.beginRecording()

        #expect(vm.isRecording)
        #expect(capture.isCapturing)
    }

    @Test("beginRecording() twice does not stack two captures")
    func beginRecordingIsIdempotent() {
        let capture = FakeKeyEventCapture()
        let vm = Self.makeVM(capture: capture)

        vm.beginRecording()
        vm.beginRecording()

        #expect(capture.startCount == 1)
    }

    @Test("A modified key press is bound, applied to the monitor, and ends recording")
    func capturedPressBindsAndStops() {
        let capture = FakeKeyEventCapture()
        let monitor = FakeHotkeyMonitor()
        let vm = Self.makeVM(capture: capture, monitor: monitor)

        vm.beginRecording()
        capture.send(keyCode: UInt16(kVK_ANSI_S), modifiers: [.command, .shift])

        #expect(vm.binding == HotkeyBinding(keyCode: UInt16(kVK_ANSI_S), modifiers: [.command, .shift]))
        #expect(monitor.applied == vm.binding)
        #expect(vm.isRecording == false)
        #expect(capture.isCapturing == false)
    }

    @Test("A bare typing key keeps recording and explains why it was refused")
    func barePressIsRefusedAndKeepsRecording() {
        let capture = FakeKeyEventCapture()
        let vm = Self.makeVM(capture: capture)

        vm.beginRecording()
        capture.send(keyCode: UInt16(kVK_ANSI_S), modifiers: [])

        #expect(vm.binding == nil)
        #expect(vm.isRecording)
        #expect(capture.isCapturing)
        #expect(vm.recordingHint != nil)
    }

    @Test("Escape ends recording and leaves the existing binding alone")
    func escapeCancelsWithoutChangingTheBinding() {
        let capture = FakeKeyEventCapture()
        let vm = Self.makeVM(capture: capture)
        vm.setBinding(HotkeyBinding(fKeyNumber: 5))

        vm.beginRecording()
        capture.send(keyCode: UInt16(kVK_Escape), modifiers: [])

        #expect(vm.binding == HotkeyBinding(fKeyNumber: 5))
        #expect(vm.isRecording == false)
    }

    @Test("Delete clears the binding and removes the monitor")
    func deleteClearsTheBinding() {
        let capture = FakeKeyEventCapture()
        let monitor = FakeHotkeyMonitor()
        let vm = Self.makeVM(capture: capture, monitor: monitor)
        vm.setBinding(HotkeyBinding(fKeyNumber: 5))

        vm.beginRecording()
        capture.send(keyCode: UInt16(kVK_Delete), modifiers: [])

        #expect(vm.binding == nil)
        #expect(monitor.applied == nil)
        #expect(vm.isRecording == false)
    }

    @Test("cancelRecording() stops listening without touching the binding")
    func cancelRecordingStops() {
        let capture = FakeKeyEventCapture()
        let vm = Self.makeVM(capture: capture)

        vm.beginRecording()
        vm.cancelRecording()

        #expect(vm.isRecording == false)
        #expect(capture.stopCount == 1)
        #expect(vm.binding == nil)
    }
}
