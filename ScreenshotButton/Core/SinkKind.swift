/// Where a capture goes once taken. Raw values are the stable encoding used
/// when persisting the hotkey action — do not rename cases without migration.
enum SinkKind: String, Sendable, Codable {
    case toPreview
    case toClipboard
    case toFolder
}
