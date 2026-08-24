/// What gets captured. Raw values are the stable encoding used when
/// persisting a `HotkeyAction` — do not rename cases without migration.
enum CaptureMode: String, Sendable, Codable {
    case window
    case area
    case fullScreen
}
