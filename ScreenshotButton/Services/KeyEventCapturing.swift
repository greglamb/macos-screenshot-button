/// Swallows local key-down events while the Settings shortcut recorder is
/// listening. Local (not global) on purpose: recording only ever happens while
/// our own Settings window is key, and a local monitor needs no Accessibility
/// permission — the user can record a shortcut before granting it.
@MainActor
protocol KeyEventCapturing: AnyObject {
    func start(handler: @escaping @MainActor (UInt16, HotkeyModifiers) -> Void)
    func stop()
}
