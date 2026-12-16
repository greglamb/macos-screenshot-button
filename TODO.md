# TODO

## Deferred from v1

- **Global hotkeys** for the four capture modes — scope-cut to keep v1 menu-only. No hotkey recorder UI, no collision-detection with macOS's built-in `Cmd-Shift-3/4/5`. (First slice — Area-to-Clipboard only — designed 2026-04-28: `docs/superpowers/specs/2026-04-28-area-to-clipboard-hotkey-design.md`.)
- ~~**Global hotkeys for the remaining capture modes**~~ — **superseded (2026-06-12)**: the single global hotkey now triggers any of the six capture actions via the Settings → Capture Hotkey "Action" picker, rather than one binding per mode.
- **Cursor inclusion** option (currently always off; matches macOS default).
- **Sparkle auto-updates** — brew handles updates for now.
- ~~**Configurable save location**~~ — **delivered (2026-06-12)** for the new "… to Folder" sink (Settings → Saving, defaults to Pictures). The "… to Preview" sink still writes to `NSTemporaryDirectory()` and hands the file to Preview by design.
- **On-screen mode indicator** during capture — relies on cursor + window-highlight cues only.

## Known limitations

- **Full-screen capture takes one display per capture**, not all displays at once (macOS's own `Cmd-Shift-3` writes one file per display). Multi-display users click the screen they want. Capturing every display in one action would need the sinks to accept more than a single `CGImage`.

- Window captures have no composited drop shadow (intentionally dropped from spec — we capture isolated window pixels via `SCScreenshotManager`, which doesn't include the system shadow).
- After granting Screen Recording permission, macOS automatically restarts the app — expected platform behavior, not a bug.
- Permission re-prompt UX is delivered via system notification; users with notifications disabled for ScreenshotButton will not see the prompt.
- Real-device Screen Recording / TCC flow has not been smoke-tested in CI; manual verification is required pre-release.
- **Live revocation of Accessibility permission is not detected.** macOS does not notify processes when a TCC permission is revoked while the app is running. The hotkey silently stops firing; the in-Settings banner only updates on the next binding change or app relaunch. A polling probe would be overkill for one hotkey.
- **Shortcut labels assume a US keyboard layout.** `KeyCodeNaming` maps virtual key codes to names from a static table. Matching is by key code, so a recorded shortcut always fires on the physical key the user pressed whatever their layout — but on AZERTY/Dvorak the *label* in Settings names the US key at that position. Fixing it means `UCKeyTranslate` against the live `TISCopyCurrentKeyboardLayoutInputSource`.
- **Freeze Screen window captures grow only for real menus.** `WindowEnumerator.menus(in:)` takes windows at the pop-up menu level. Popovers, autocomplete lists and menus that a web page draws itself are in the capture only where they overlap the window's frame. An area capture always includes them.
- **Freeze Screen pictures one display.** A window that spans two displays is cut at the edge of the frozen one.
- **CI does not test `KeyEventTap`.** Its tests post real key events, which needs Accessibility permission, so they run only on a Mac where the test host has it.
- **Modifier-only shortcuts are not supported** (e.g. double-tap ⌘). The recorder acts on key-down, and `flagsChanged` events carry no key. No demand for it yet.
- **Cross-app hotkey collisions are not detected.** `NSEvent.addGlobalMonitorForEvents` is observe-only — if another app has bound the same key globally, both fire on the same keystroke. Documented constraint of the chosen API; would require Carbon `RegisterEventHotKey` to detect.
- **App Sandbox not adopted.** If sandbox is later required (e.g. for App Store distribution), the hotkey feature relies on `AXIsProcessTrustedWithOptions` (Accessibility TCC); sandboxed apps cannot add themselves to the Accessibility list programmatically and would need an alternate approach.

- **The scheduled Security workflow is off** (2026-12-16) — GitHub disabled it after a period of no repository activity, and it stays off by choice. `gh workflow enable security.yml` turns it on again.

## Follow-ups discovered during implementation

- `ARCHITECTURE.md` lists module sub-directories that materialized as the matching tasks landed; keep it in sync as the layout evolves.
- The `xcode-build-server`-driven SourceKit index occasionally lags after `xcodegen generate`; `bin/regen` already runs both. If LSP diagnostics persist, run `./bin/regen` again.
- **Reveal-in-Finder on notification click** — clicking the "Screenshot saved to <folder>" notification should open the folder/select the file in Finder. Deferred from the 2026-06-12 hotkey-action/folder-sink design; needs a UNNotificationCategory with a reveal action plus a delegate route in `Notifier`.
- **Two Dependabot PRs wait for a merge** (2026-12-16) — #4 (`actions/checkout` 4 to 7) and #1 (`softprops/action-gh-release` 2 to 3). Both majors move to Node 24, and the inputs that the workflows use did not change. PR checks do not run `release.yml`, so the next release is the first real test of both.

## Deferred from HDMI-capture fixes (2026-04-17)

- **Notification authorization still prompts under test.** `RunContext.isRunningTests()` now gates the Accessibility probe at launch so `xcodebuild test` stops raising the "would like to control this computer" dialog, but `Notifier.requestAuthorization()` is not gated. It has not been a problem in practice (notification grants are keyed to bundle id, not code signature, so it prompts once), but gate it too if it starts firing per-run.
- **Local test runs must not pass `CODE_SIGN_IDENTITY=-`.** Debug builds are deliberately signed "Developer ID Application" so TCC grants survive rebuilds; overriding with ad-hoc signing changes the designated requirement to a per-build cdhash and re-triggers permission prompts. Use the plain command `bin/setup` prints.

- **Capture-dimension debug logging in `SCScreenshotManagerAdapter`** — the `pointPixelScale`/`width`/`height` wiring is now correct, but silent when wrong. A single `os.Logger.debug("capture dims: \(w)x\(h) @ scale=\(filter.pointPixelScale)")` gated `#if DEBUG` would surface a future regression of this class without shipping verbose logs to users. Flagged during Task 2 code review; out of scope for the fix commit itself.

## Cursor change/hide during capture overlay — NOT SHIPPING (2026-04-20)

The `.pointingHand` / `.crosshair` cursor swap during window/area capture has never been visibly working on the development hardware (macOS 26.2, multi-display with HDMI + Retina). The v0.0.6 CHANGELOG claimed to have fixed this; the fix never actually took effect but wasn't caught because no visual verification happened.

On 2026-04-19/20 we attempted ~15 distinct approaches over a long debug session, all unsuccessful:

1. `addCursorRect` in `resetCursorRects()`.
2. `.cursorUpdate` tracking-area option + `cursorUpdate(with:)` override calling `.set()`.
3. `cursor.set()` in `mouseMoved`.
4. `NSApp.windows.forEach { $0.disableCursorRects() }` around push/pop.
5. Layer `backgroundColor` alpha sweeps (0.05, 0.15, 1.0).
6. Panel `isOpaque = true` with near-zero-alpha background.
7. `NSPanel` → `NSWindow` (dropped `.nonactivatingPanel`).
8. `canBecomeMain = true`.
9. Explicit `NSApp.activate(ignoringOtherApps: true)` before `makeKeyAndOrderFront`.
10. Delaying `pushCursor()` one runloop tick after `makeKeyAndOrderFront` via `Task { @MainActor }`.
11. Panel level `.screenSaver` → `.statusBar`.
12. Panel `backgroundColor` `.clear` → `NSColor.black.withAlphaComponent(0.01)` for hit-testing.
13. Full Capso-pattern mirror: `NSCursor.hide()` + custom crosshair reticle, `_setPreventsActivation:` private SPI, tracking area installed in `init()`, `invalidateCursorRects` + `displayIfNeeded` in `prepareForPresentation`.
14. `makeFirstResponder` explicit call.
15. Various combinations of the above.

Verified-correct state from logs on the final attempt:
- `NSApp.isActive = true`, panel is `keyWindow`, tracking area dispatches events correctly.
- `cursorUpdate(with:)` fires on tracking-area entry.
- `NSCursor.set()` IS accepted at the app-process level — `NSCursor.current === <our cursor>` after `set()`.
- But `NSCursor.currentSystem` is a **different** `NSCursor` instance — the window server renders a cursor we didn't ask for.
- `NSCursor.hide()` called with no un-hide in between — cursor stays visible anyway.

Capso (github.com/lzhgus/Capso) ships with the exact same hide-and-reticle pattern and it works for them. Something is different between their environment and ours that we haven't identified. Candidates: macOS 26.2 behavior change, per-user/per-machine system state, HDMI display driver quirk, accessibility setting, or a subtle code path we missed.

**Shipped posture:** no cursor change, no reticle, no cursor hiding. The system arrow shows in both window and area modes. The hovered-window highlight rectangle (window mode) and the dragged selection rectangle (area mode) provide visual feedback — same as it has been since v0.0.6.

**Next steps for a future attempt:**
- Reproduce on a different macOS machine to narrow whether it's environmental. If it works elsewhere, look for per-user state (`defaults`, `tccutil`, accessibility settings).
- Investigate `CGSSetWindowProperty` / private `HIServices` cursor SPIs that Shottr/CleanShot may use.
- Try without `LSUIElement` for a debug session: flip to `.regular` activation policy temporarily and see if cursor works. If yes, the cause is LSUIElement-specific and there may be a workaround.
- Add Developer Forums / Radar thread; Apple engineers may be able to clarify the cursor-dispatch rules.

Full history preserved in git on the `fix/capture-bugs` branch (commits from 2026-04-19 and 2026-04-20 in the `NSCursor` / `OverlayView` / `OverlayPanel` cursor attempts). The panel config, `Project.yml` (Developer ID signing), and convention docs from this session all ship — only the cursor code is reverted.

## Deferred from final code review (open for v1.1)

- **Integration test for `OverlayManager`** — `OverlayManagerTests` covers the start of a live capture and the frozen flow end to end. Live delivery, its error paths and cancellation during delivery still have no direct tests.
- **Re-entry handling in `OverlayManager.begin`** — currently a silent no-op when a session is already in flight. Consider dismissing the in-flight session first, or surfacing a console log. A live capture started from the menu bar does replace a frozen one; pressing the hotkey again while frozen still does nothing.
- **Tighter window-picker filtering** — the current `SCShareableContent` filter excludes off-screen/minimized/untitled windows, but still admits sub-pixel windows (tooltips, invisible helpers) and non-normal layers (menu bar, floating panels). If users report picking chrome, add `frame.width/height >= 20` and `windowLayer == 0`.
- **`Casks/screenshotbutton.rb` `zap trash:` audit (resolved 2026-04-14):** Confirmed `LaunchAtLogin.setEnabled` writes the `launchAtLogin` flag via `UserDefaults.standard`, which lands in `~/Library/Preferences/dev.greglamb.ScreenshotButton.plist`. The existing `zap trash:` entry is correct; no change needed.
- **`SettingsView` accessibility label on "Open Settings" button** — flagged in Task 10 code review (2026-04-28). The Picker has `.accessibilityLabel("Area-to-Clipboard hotkey")`; the banner's `Button("Open Settings")` should also get `.accessibilityLabel("Open Input Monitoring settings")` so VoiceOver users encountering the row out of context disambiguate which "Settings" is being opened.
- **`SettingsView` fixed-frame vs. Dynamic Type** — flagged in Task 10 code review (2026-04-28). The `.frame(width: 480, height: 340)` is the spec'd choice for v1 and matches the macOS preferences pattern, but at very large Dynamic Type / accessibility text sizes the long Fn-tip text could clip. Re-evaluate after Task 13's manual verification on real hardware. If clipping appears, swap to `.frame(minWidth: 480, minHeight: 340)`. Re-flagged in the Task 12 code review (2026-06-12) after the Saving section grew the window.

## Rejected approaches

### Area-to-Clipboard hotkey design (2026-04-28)

Considered and rejected during brainstorming for `docs/superpowers/specs/2026-04-28-area-to-clipboard-hotkey-design.md`:

- **Carbon `RegisterEventHotKey`** — initial recommendation. Modern API preferred by user; the "intercept" property of Carbon stops mattering once Fn+F-key is the input gesture (no competing system action to step on).
- **Submenu inside the menu-bar dropdown (no Settings window)** — cheaper to ship but contradicts the user's explicit request for "an options screen opened from the drop down menu." Doesn't scale past one row.
- **Hotkey recorder UI (any modifier + any key)** — overbuilt for a single-binding v1. `Picker<F1…F19>` matches "function key" framing exactly.
- **F-key + optional modifiers** — briefly recommended; rejected by user in favor of plain F-keys with Fn handled by the OS.
- **`PreferencesStore` protocol around `UserDefaults`** — YAGNI. Tests inject `UserDefaults(suiteName: UUID().uuidString)` directly per Apple's documented testing pattern.
- **Expose all four capture modes in v1** — rejected in favor of A→C only. Persistence is dictionary-typed so adding rows is a UI-only change later.
- **Live revocation polling** — overkill for one hotkey. We surface denial state on the next `apply` call instead.
