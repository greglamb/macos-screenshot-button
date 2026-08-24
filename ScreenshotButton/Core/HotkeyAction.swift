/// One of the nine capture actions (mode × sink). Persisted as the action the
/// global hotkey performs; also the single source of truth for the
/// user-facing action names shown in the menu and in Settings.
struct HotkeyAction: Hashable, Sendable, Codable {
    let mode: CaptureMode
    let sink: SinkKind

    /// Matches the hotkey behavior that shipped before the action was
    /// selectable, so existing users see no change.
    static let defaultAction = HotkeyAction(mode: .area, sink: .toClipboard)

    /// All nine actions, grouped by sink in menu order.
    static let all: [HotkeyAction] = [
        HotkeyAction(mode: .window, sink: .toPreview),
        HotkeyAction(mode: .area, sink: .toPreview),
        HotkeyAction(mode: .fullScreen, sink: .toPreview),
        HotkeyAction(mode: .window, sink: .toClipboard),
        HotkeyAction(mode: .area, sink: .toClipboard),
        HotkeyAction(mode: .fullScreen, sink: .toClipboard),
        HotkeyAction(mode: .window, sink: .toFolder),
        HotkeyAction(mode: .area, sink: .toFolder),
        HotkeyAction(mode: .fullScreen, sink: .toFolder),
    ]

    var label: String {
        let modeName: String
        switch mode {
        case .window: modeName = "Window"
        case .area: modeName = "Area"
        case .fullScreen: modeName = "Full Screen"
        }
        let sinkName: String
        switch sink {
        case .toPreview: sinkName = "Preview"
        case .toClipboard: sinkName = "Clipboard"
        case .toFolder: sinkName = "Folder"
        }
        return "\(modeName) to \(sinkName)"
    }
}
