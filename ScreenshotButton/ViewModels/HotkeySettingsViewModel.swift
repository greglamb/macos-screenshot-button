import Foundation
import Observation

@Observable
@MainActor
final class HotkeySettingsViewModel {
    static let defaultsKey = "areaToClipboardHotkey"

    private(set) var binding: HotkeyBinding?
    private(set) var permissionDenied: Bool = false
    // Persisted via HotkeyActionStore (unlike `binding`, which the VM persists
    // itself) because the app's hotkey callback reads the same store at fire time.
    private(set) var action: HotkeyAction
    /// Persisted via FreezeScreenStore, for the same reason as `action`.
    private(set) var freezesScreen: Bool

    /// True while the recorder is listening for the next key press.
    private(set) var isRecording: Bool = false
    /// Why the last press during recording was refused, if it was.
    private(set) var recordingHint: String?

    private let monitor: any HotkeyMonitoring
    private let defaults: UserDefaults
    private let opener: any URLOpening
    private let notifier: any Notifying
    private let keyCapture: any KeyEventCapturing

    init(monitor: any HotkeyMonitoring,
         defaults: UserDefaults,
         opener: any URLOpening,
         notifier: any Notifying,
         keyCapture: any KeyEventCapturing = SystemKeyEventCapture()) {
        self.monitor = monitor
        self.defaults = defaults
        self.opener = opener
        self.notifier = notifier
        self.keyCapture = keyCapture
        self.binding = Self.load(from: defaults)
        self.action = HotkeyActionStore.load(from: defaults)
        self.freezesScreen = FreezeScreenStore.load(from: defaults)
    }

    func setBinding(_ new: HotkeyBinding?) {
        persist(new)
        binding = new
        applyBinding()
    }

    private func applyBinding() {
        let outcome = monitor.apply(binding: binding, consumesKey: freezesScreen)
        switch outcome {
        case .applied:
            permissionDenied = false
        case .permissionDenied:
            permissionDenied = true
            notifier.postPermissionDenied(kind: .accessibility)
        }
    }

    // MARK: - Recording

    /// Start listening for the next key press and bind whatever it turns out to
    /// be. Esc leaves the current binding alone; Delete clears it.
    func beginRecording() {
        guard !isRecording else { return }
        isRecording = true
        recordingHint = nil
        keyCapture.start { [weak self] keyCode, modifiers in
            self?.handleRecorded(keyCode: keyCode, modifiers: modifiers)
        }
    }

    func cancelRecording() {
        guard isRecording else { return }
        endRecording()
    }

    private func handleRecorded(keyCode: UInt16, modifiers: HotkeyModifiers) {
        switch HotkeyRecording.outcome(keyCode: keyCode, modifiers: modifiers) {
        case .captured(let new):
            endRecording()
            setBinding(new)
        case .cancelled:
            endRecording()
        case .cleared:
            endRecording()
            setBinding(nil)
        case .needsModifier:
            // Keep listening — the user has not chosen anything valid yet.
            recordingHint = "Hold ⌘, ⌥, ⌃, or ⇧ with that key, or pick a function key."
        }
    }

    private func endRecording() {
        keyCapture.stop()
        isRecording = false
        recordingHint = nil
    }

    /// The action picker never touches the monitor — which key fires is a
    /// separate concern from what it does when fired.
    func setAction(_ new: HotkeyAction) {
        HotkeyActionStore.save(new, to: defaults)
        action = new
    }

    /// Freezing needs the shortcut's key consumed, or the key press itself can
    /// close the menu the user wants to capture. No-op on the monitor without a
    /// shortcut, so it never prompts for Accessibility early.
    func setFreezesScreen(_ new: Bool) {
        FreezeScreenStore.save(new, to: defaults)
        freezesScreen = new
        if binding != nil { applyBinding() }
    }

    private func persist(_ value: HotkeyBinding?) {
        if let value, let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: Self.defaultsKey)
        } else {
            defaults.removeObject(forKey: Self.defaultsKey)
        }
    }

    /// Apply the persisted binding (if any) to the live monitor. Call once at app launch.
    /// No-op when no binding is saved — avoids the Accessibility permission probe entirely.
    func start() async {
        guard binding != nil else { return }
        applyBinding()
    }

    func openAccessibilitySettings() {
        opener.open(Notifier.accessibilitySettingsURL)
    }

    private static func load(from defaults: UserDefaults) -> HotkeyBinding? {
        guard let data = defaults.data(forKey: defaultsKey) else { return nil }
        return try? JSONDecoder().decode(HotkeyBinding.self, from: data)
    }
}
