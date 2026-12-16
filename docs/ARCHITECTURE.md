# Architecture

## Overview

**macos-screenshot-button** is a macOS utility (Swift/SwiftUI) for capturing a window, a drawn region, or a whole display to a PNG file (opened in Preview), saved straight to a chosen folder, or the system clipboard.

- Platform: macOS 14+ (Sonoma)
- Language: Swift 6 (strict concurrency)
- UI: SwiftUI (`MenuBarExtra` + `@Observable`) with thin AppKit overlay (`NSPanel`) for capture-time event capture
- Persistence: none
- Distribution: Homebrew cask hosted in this repo, signed and notarized via GitHub Actions

## Project file generation

The Xcode project (`ScreenshotButton.xcodeproj`) is generated from `Project.yml` via [XcodeGen](https://github.com/yonaskolb/XcodeGen). Source of truth is `Project.yml`; the generated `.xcodeproj` is committed for low-friction `xcodebuild` use but always regenerable.

To set up a fresh checkout:
```
./bin/setup
```

This installs XcodeGen and `xcode-build-server` via Homebrew if missing, regenerates the `.xcodeproj`, and writes `buildServer.json` so SourceKit understands the project structure.

## Module layout

```
ScreenshotButton/
├── Core/              value types: CaptureMode, SinkKind, CapturedWindow, AreaGeometry,
│                      HitTesting, ScreenCoordinates, HotkeyAction, ScreenshotFilename,
│                      RunContext, HotkeyBinding, HotkeyModifiers, KeyCodeNaming,
│                      HotkeyRecording, FrozenScreen, OpenMenu
├── Services/          protocol-wrapped Apple APIs (paired files: FooProtocol.swift +
│                      SystemFoo.swift): WindowEnumerator, Capturer, FileSink, ClipboardSink,
│                      LaunchAtLogin, TempCleanup, Notifier, PNGEncoder, HotkeyMonitor,
│                      FolderSink, SaveFolderStore, HotkeyActionStore, FolderPicking (+SystemFolderPicker),
│                      KeyEventCapturing (+SystemKeyEventCapture), KeyEventTap, FreezeScreenStore
├── Session/           CaptureSession (state machine), CaptureController (coordinator)
├── Views/             SwiftUI views + AppKit view subclasses: MenuView, OverlayView, OverlayPanel, FrozenBackdropView, SettingsView, SettingsWindow
├── ViewModels/        @Observable coordinators + handlers: OverlayManager, AutolaunchToggleHandler, HotkeySettingsViewModel, SaveFolderViewModel
├── Info.plist         generated from Project.yml
└── ScreenshotButtonApp.swift   @main entry point

ScreenshotButtonTests/
├── Core/              pure-logic tests (Swift Testing)
├── Services/          service tests with injected fakes
├── Session/           state-machine and coordinator tests
├── UI/                AutolaunchHandlerTests (ViewModel tests mirror ViewModels/)
├── ViewModels/        HotkeySettingsViewModelTests, SaveFolderViewModelTests, OverlayManagerTests
├── Fakes/             FakeSCShareableContent, FakeScreenshotManager (actor),
│                      FakeFileWriter, FakePreviewOpener, FakePasteboard, FakeSMAppServiceAPI,
│                      FakeURLOpener, FakeNotifying, FakeFolderPicker
└── Support/           Tags.swift (Swift Testing custom tags: .slow, .fileSystem, .ui)
```

(Sub-directories are created as the corresponding tasks land.)

## Dependencies

None. The app uses only system frameworks: SwiftUI, AppKit, ScreenCaptureKit, ServiceManagement, UserNotifications, Foundation, CoreGraphics, ImageIO.

## Data flow

```
Menu click  →  OverlayManager.begin(mode:sink:)
            →  CaptureController.start(mode:sink:)  (CaptureSession → .capturing)
            →  Per-screen NSPanel overlays presented
            →  User clicks a window, drags a rectangle, OR clicks a display
            →  OverlayManager.didClickWindow / didCompleteArea / didClickFullScreen
            →  CaptureController.commitWindow / commitArea / commitFullScreen
                 (CaptureSession → .delivering)
            →  Capturer.capture(target)  →  CGImage
            →  Sink:
                 .toPreview     → PNGEncoder → FileWriter → PreviewOpener (NSWorkspace)
                 .toClipboard   → NSImage → PasteboardWriting
                 .toFolder      → PNGEncoder → FileWriter (SaveFolderStore folder) → Notifier
            →  CaptureSession.finish() → .idle

Hotkey press (any key + modifier set recorded in Settings; function keys may be
bare. Delivered via global event monitor, matched exactly on Cmd/Opt/Ctrl/Shift)
            →  NSEvent global monitor fires (HotkeyMonitor)
            →  onFire callback (configured in ScreenshotButtonApp.init)
            →  HotkeyActionStore.load() → OverlayManager.begin(mode:sink:)
            →  (same downstream flow as menu click)

Hotkey press with Freeze Screen on
            →  KeyEventTap consumes the key, so it cannot close an open menu
            →  OverlayManager notes the open menus, then pictures the display
                 under the pointer, before any overlay appears
            →  One overlay shows the picture; other displays stay live
            →  FrozenScreen.picture(of:) cuts the chosen region
            →  CaptureController.commitPicture → Sink
```

## Design and plan documents

- Spec: `docs/superpowers/specs/2026-04-14-screenshotbutton-design.md`
- Plan: `docs/superpowers/plans/2026-04-14-initial-implementation.md`
