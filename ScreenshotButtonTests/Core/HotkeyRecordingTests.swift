import Carbon.HIToolbox
import Testing

@testable import ScreenshotButton

@Suite("HotkeyRecording")
struct HotkeyRecordingTests {
    @Test("A printable key with a modifier is captured")
    func printableKeyWithModifierIsCaptured() {
        let outcome = HotkeyRecording.outcome(keyCode: UInt16(kVK_ANSI_S), modifiers: [.command, .shift])
        #expect(outcome == .captured(HotkeyBinding(keyCode: UInt16(kVK_ANSI_S), modifiers: [.command, .shift])))
    }

    @Test("A bare function key is captured — it needs no modifier")
    func bareFunctionKeyIsCaptured() {
        let outcome = HotkeyRecording.outcome(keyCode: UInt16(kVK_F5), modifiers: [])
        #expect(outcome == .captured(HotkeyBinding(keyCode: UInt16(kVK_F5), modifiers: [])))
    }

    @Test("A bare printable key is rejected rather than bound")
    func barePrintableKeyIsRejected() {
        #expect(HotkeyRecording.outcome(keyCode: UInt16(kVK_ANSI_S), modifiers: []) == .needsModifier)
    }

    @Test("Escape alone cancels recording and leaves the binding untouched")
    func escapeCancels() {
        #expect(HotkeyRecording.outcome(keyCode: UInt16(kVK_Escape), modifiers: []) == .cancelled)
    }

    @Test("Escape with a modifier is a bindable shortcut, not a cancel")
    func modifiedEscapeIsBindable() {
        let outcome = HotkeyRecording.outcome(keyCode: UInt16(kVK_Escape), modifiers: [.command])
        #expect(outcome == .captured(HotkeyBinding(keyCode: UInt16(kVK_Escape), modifiers: [.command])))
    }

    @Test("Delete alone clears the binding", arguments: [UInt16(kVK_Delete), UInt16(kVK_ForwardDelete)])
    func deleteClears(keyCode: UInt16) {
        #expect(HotkeyRecording.outcome(keyCode: keyCode, modifiers: []) == .cleared)
    }
}
