import AppKit

@MainActor
struct SystemFolderPicker: FolderPicking {
    func pickFolder(startingAt current: URL) async -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = current
        panel.prompt = "Choose"
        // The app is LSUIElement: with no key window, an app-modal panel can
        // surface behind other apps. Anchor to the key window (the Settings
        // window, in the only current call path); otherwise activate the app
        // and fall back to app-modal.
        if let window = NSApp.keyWindow {
            let response = await panel.beginSheetModal(for: window)
            return response == .OK ? panel.url : nil
        }
        NSApp.activate(ignoringOtherApps: true)
        let response = await panel.begin()
        return response == .OK ? panel.url : nil
    }
}
