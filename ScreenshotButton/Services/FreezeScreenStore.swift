import Foundation

/// Persists whether the global hotkey captures from a still picture of the
/// screen. Read by HotkeySettingsViewModel and by the hotkey callback at fire
/// time, like `HotkeyActionStore`.
enum FreezeScreenStore {
    static let defaultsKey = "hotkeyFreezesScreen"

    static func load(from defaults: UserDefaults) -> Bool {
        defaults.bool(forKey: defaultsKey)
    }

    static func save(_ value: Bool, to defaults: UserDefaults) {
        defaults.set(value, forKey: defaultsKey)
    }
}
