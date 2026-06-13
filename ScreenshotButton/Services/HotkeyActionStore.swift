import Foundation

/// Persists which capture action the global hotkey performs. Read by both
/// HotkeySettingsViewModel (Settings UI) and the hotkey callback in
/// ScreenshotButtonApp (at fire time) — keeping the knowledge in one place
/// and avoiding a monitor ↔ view-model construction cycle.
enum HotkeyActionStore {
    static let defaultsKey = "hotkeyAction"

    static func load(from defaults: UserDefaults) -> HotkeyAction {
        guard let data = defaults.data(forKey: defaultsKey),
              let action = try? JSONDecoder().decode(HotkeyAction.self, from: data)
        else { return .defaultAction }
        return action
    }

    static func save(_ action: HotkeyAction, to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(action) else { return }
        defaults.set(data, forKey: defaultsKey)
    }
}
