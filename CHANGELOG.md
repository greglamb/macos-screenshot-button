# Changelog

All notable user-facing changes to ScreenshotButton are documented here.

## [Unreleased]

### Added

### Changed

### Fixed

### Removed

## [v0.0.12] - 2026-12-16

### Added

- **Freeze Screen, for capturing open menus.** Settings → Capture Hotkey → **Freeze Screen** makes the shortcut take a still picture of the display under the pointer first, then lets you pick a window, an area, or the whole display from that picture. Menus and drop-downs that would close are still in the capture, and a window capture includes the window's open menus. Other displays stay live. Off by default; captures started from the menu bar icon are always live.

### Changed

- While Freeze Screen is on, the shortcut no longer reaches the app you are using.

### Fixed

- **Settings window dropped behind other windows after a menu or the folder picker closed.** Choosing an action no longer sends it away, so you can change several settings in a row.
- **Wrong display with the pointer at the very top of the screen.** The highlight could be missing, or appear on the display above, when a capture started with the pointer on the top row of pixels.
- **Homebrew deprecation warning.** The cask now states its macOS requirement in the current form, so `brew` no longer warns about `depends_on macos:`. Sonoma or newer is still the requirement.

## [v0.0.11] - 2026-08-24

### Fixed

- **Full-screen capture highlighted every display at once.** On a multi-monitor Mac all screens lit up together, so the highlight said nothing about which one you were about to capture. Only the display under the pointer highlights now. Clicking always captured the right screen — this was the highlight alone.

## [v0.0.10] - 2026-08-24

### Added

- **Any key combination as the global shortcut.** Settings → Capture Hotkey replaces the F1–F19 menu with a recorder: click **Record Shortcut**, press the combination you want (⇧⌘4, ⌃⌥C, F13 — anything), and it is bound. Esc cancels, Delete clears, and **Clear** unbinds. Function keys still work on their own; every other key needs at least one of ⌘⌥⌃⇧ so ordinary typing can't trigger a capture. Existing saved F-key shortcuts carry over untouched.
- **Full-screen capture.** A third capture mode joins Window and Area: "Full Screen to Preview", "Full Screen to Clipboard", and "Full Screen to Folder" capture an entire display. Overlays appear on every screen; click the one you want. On a multi-display Mac this is how you pick which screen gets captured. Available to the global hotkey too, via Settings → Capture Hotkey → Action.

### Changed

- Settings now warns that a shortcut also reaches whatever app you are using, and the F-key tip explains that function keys are the only shortcuts that work without a modifier.
- **Space now cycles three modes** mid-capture — Window → Area → Full Screen → Window — rather than swapping between two.

### Fixed

### Removed

## [v0.0.9] - 2026-06-12

### Added

- **"… to Folder" capture options.** "Window to Folder" and "Area to Folder" save a timestamped PNG (`ScreenshotButton-yyyy-MM-dd-HH-mm-ss.png`) straight into a configurable folder — no Preview, no save dialog. A notification ("Screenshot saved to <folder>") confirms each save; failures surface as the existing "Capture failed" notification.
- **Save folder setting.** Settings → Saving shows the current save folder with a Choose… button (standard folder picker). Defaults to the user's Pictures folder.
- **Selectable hotkey action.** Settings → Capture Hotkey gains an "Action" picker: the global hotkey can now trigger any of the six capture actions. Defaults to "Area to Clipboard" (the previous hardcoded behavior), so existing setups are unchanged.

### Changed

- Menu items "Window to File" / "Area to File" renamed to "Window to Preview" / "Area to Preview" — they have always opened the capture in Preview, and the new "… to Folder" options are the ones that write a file you keep.
- The Settings hotkey picker is now labeled "Hotkey" (was "Area to Clipboard", which stopped being accurate once the action became selectable), and the section header is "Capture Hotkey".

## [v0.0.8] - 2026-04-29

### Added

- **Configurable global hotkey for Area-to-Clipboard.** A new "Settings…" entry in the menu-bar dropdown opens a Settings window with an F1–F19 picker. Pressing the chosen function key from any app starts the area-selection overlay and copies the result to the clipboard. The first time you select a key, macOS prompts for *Accessibility* permission in System Settings → Privacy & Security. v1 supports plain F-keys (with or without the Fn modifier) — Cmd/Opt/Ctrl/Shift still count as modifiers and are rejected. On Macs that map F1–F12 to media keys, hold **Fn** or enable *"Use F-keys as standard function keys"* in System Settings → Keyboard.

### Changed

- Menu-bar icon now switches to a `viewfinder` glyph while a capture is in progress (overlay open or capture being processed), reverting to the resting `camera.metering.center.weighted` glyph when idle.

### Fixed

- Hotkey now correctly requests *Accessibility* permission (via `AXIsProcessTrustedWithOptions`) instead of *Input Monitoring* (IOHID). `NSEvent.addGlobalMonitorForEvents` for keyboard events requires Accessibility per Apple's documentation; Input Monitoring produced no events even when granted.
- **Fn+F-key combinations now work.** Pressing Fn+F12 on a default-config Apple keyboard generates a `keyDown` with the `.function` modifier flag. The previous strict "no modifiers" check rejected this; the fix only rejects intentional modifiers (Cmd, Opt, Ctrl, Shift).
- **"Settings…" menu entry now actually opens the Settings window above other apps.** For `LSUIElement = true` apps (no Dock icon), `SettingsLink` opens the window but doesn't activate the app — and `.simultaneousGesture` does not reliably fire inside a `MenuBarExtra` menu (verified via diagnostic logging — the gesture closure never ran). The fix replaces `SettingsLink` with a `Button` that uses `@Environment(\.openSettings)` and briefly switches the app's activation policy to `.regular` so the window can surface; the policy reverts to `.accessory` on `NSWindow.willCloseNotification` for the Settings window. The Dock icon is briefly visible while Settings is open.

## [v0.0.7] - 2026-04-20

### Added

- Menu footer now shows the running app version (e.g. "Version 0.0.6"). Released builds display the git-tag version (via `MARKETING_VERSION` on the release workflow's `xcodebuild` command); local dev builds show `dev-<short-sha>` (stamped by a Project.yml postBuildScript). No manual version bumps anywhere — tag → push → published version visible in the menu.

### Changed

- App icon and menu-bar glyph redesigned around the SF Symbol `camera.metering.center.weighted` — a rounded-rect frame with a concentric ring and filled center dot. The menu-bar icon now uses the symbol directly; the app icon retains the blue→indigo squircle background but replaces the four L-shaped viewfinder corners with a design that mirrors the symbol.

### Fixed

- Window captures no longer produce an oversized PNG on non-Retina (e.g. HDMI) external monitors. The capture now uses `SCContentFilter.pointPixelScale` rather than a hardcoded `* 2`, so the output matches the filter's native pixel area on every display scale — window content previously ended up stuck in the top-left quadrant of a canvas twice the intended size on non-Retina displays.
- Single click on a window now registers properly during window selection mode. Previously, the first click was consumed by the `nonactivatingPanel` as a window-key transition, requiring a second click to actually select the window. Now `acceptsFirstMouse(for:)` on the overlay view allows the first click to fire `mouseDown` directly.

## [v0.0.6] - 2026-04-16

### Fixed

- Cursor change during capture now actually takes effect: switched from `addCursorRect`/`NSCursor.set()` (which the window server clobbers on borderless `nonactivatingPanel`s at `.screenSaver` level) to `NSCursor.push()`/`pop()` keyed to the overlay-present/dismiss/Space-toggle lifecycle. Crosshair in area mode, pointing hand in window mode.
- Window picker now only highlights normal-level app windows visible on screen. Excludes the desktop wallpaper, dock, menu bar, notification center, floating panels, and sub-pixel helper windows. When overlapping windows share a click point, the **frontmost** window wins — z-order sourced from `CGWindowListCopyWindowInfo` (documented front-to-back) rather than SCK's undocumented ordering or area heuristics.

## [v0.0.5] - 2026-04-16

### Added

- App icon — a blue-gradient rounded square with a white viewfinder motif. Generated programmatically via `bin/gen-icon` so it can be regenerated reproducibly without a design tool.
- Menu bar app with four capture modes: **Window to File**, **Area to File**, **Window to Clipboard**, **Area to Clipboard**.
- Per-screen click-to-select-window overlay; drag-to-draw rectangle for area mode.
- **Space** key toggles between window and area mode mid-capture; **Esc** cancels.
- File captures save a PNG to a temp folder and open it in Preview.
- Clipboard captures copy the image to the system pasteboard as `NSImage`.
- **Launch at Login** toggle (backed by `SMAppService`).
- Notification-based handling for Screen Recording permission denial, with an "Open Settings" action.
- Stale temp screenshots older than 24h are pruned automatically on app launch.
- Signed and notarized distribution via Homebrew cask hosted in this repo.
- Mid-capture Screen Recording revocation surfaces the same notification banner with an "Open Settings" action as a denied first capture.

### Fixed

- Release workflow now bumps the cask **before** publishing the GitHub release, with `git fetch && checkout main && pull --ff-only` to prevent racing concurrent pushes; users never see a release whose cask points at the prior version.
- Launch-time temp pruning runs in a structured `.task(priority: .background)` rather than an unstructured `Task.detached(...).value` nested inside `.task`.
- `NSScreen.displayID` helper falls back to `CGMainDisplayID()` instead of `0` (which is not a valid display ID) when `NSScreenNumber` is missing, and logs the fallback via `os.Logger` so real regressions are visible in Console.
- Launch-at-Login toggle failures now surface via a notification banner instead of silently reverting, so the user knows why the toggle snapped back.
- `Notifier.requestAuthorization` now fires eagerly at app launch (in parallel with temp-file pruning via `async let`), so the first permission-denied banner can't race the auth prompt.
- Cursor now changes during capture: **crosshair** in area mode, **pointing hand** in window mode. Set directly via `NSCursor.set()` from `cursorUpdate` and `mouseMoved` because cursor-rects don't reliably propagate through borderless `nonactivatingPanel`s at `.screenSaver` level. Toggles live with **Space**.
- Window picker now excludes minimized and hidden windows — only windows visible on screen are selectable.
- Window highlight and area capture now correctly handle the Quartz↔Cocoa Y-axis flip. ScreenCaptureKit returns frames in top-left-origin Quartz space; the rest of the app uses bottom-left-origin Cocoa space. The mismatch was making the picker highlight whichever windows happened to overlap the inverted Y, and area captures were grabbing the wrong region of the screen. `OverlayManager` now flips at the SCK boundary so hit-testing, highlight drawing, and `SCStreamConfiguration.sourceRect` all share one coordinate space.
- CI cask-bump step now uses POSIX `[[:space:]]` in the `sed -E` regex (BSD `sed` on macOS doesn't understand the `\s` extension), and computes the DMG SHA *after* `codesign --force` runs, so brew installs match the file actually published in the release.

### Changed

- Repository slug renamed from `macos-screenshot-button` to `macos-screenshot-button-app`. Install command is now:
  ```
  brew tap greglamb/macos-screenshot-button-app https://github.com/greglamb/macos-screenshot-button-app
  brew install --cask screenshotbutton
  ```
  The Xcode target, bundle identifier (`dev.greglamb.ScreenshotButton`), and DMG filename are unchanged.
- Release workflow now gracefully degrades when signing secrets are absent: publishes an unsigned DMG with Gatekeeper-bypass instructions in the release notes instead of failing. Homebrew cask is not updated for unsigned releases, so `brew install` keeps pointing at the most recent signed build.
