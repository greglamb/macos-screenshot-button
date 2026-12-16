import AppKit
import Testing

@testable import ScreenshotButton

@MainActor
@Suite("Settings window")
struct SettingsWindowTests {
    private func window<W: NSWindow>(_ type: W.Type, _ style: NSWindow.StyleMask) -> W {
        let window = W(contentRect: .zero, styleMask: style, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentViewController = NSViewController()
        return window
    }

    @Test("A titled window is the Settings window")
    func titledWindow() {
        #expect(window(NSWindow.self, [.titled, .closable]).isSettingsWindow)
    }

    @Test("A closing menu is not the Settings window")
    func menuWindow() {
        #expect(window(NSWindow.self, .borderless).isSettingsWindow == false)
    }

    @Test("A closing folder picker is not the Settings window")
    func folderPicker() {
        #expect(window(NSPanel.self, [.titled, .closable]).isSettingsWindow == false)
    }
}
