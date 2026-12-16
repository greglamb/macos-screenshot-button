# Freeze Screen — design

**Date:** 2026-12-16
**Status:** Approved in conversation

## Problem

An open menu closes before it can be captured with the global hotkey:

1. `OverlayManager.present()` makes the overlay panel key, so the menu's app loses keyboard focus.
2. The picture is taken after the user clicks, and that click closes the menu.
3. `HotkeyMonitor` uses a global `NSEvent` monitor, which only observes. The key press also reaches the app that shows the menu and can close it.

Window capture could not include a menu even if it stayed open: a menu is a separate window, and `SCContentFilter(desktopIndependentWindow:)` captures one window.

## Decision

A **Freeze Screen** switch in Settings → Capture Hotkey, under **Action**. Off by default. It applies to whatever action the hotkey runs. With it off, capture works as before.

With it on, a hotkey press:

1. Is consumed, so no other app sees it.
2. Takes a picture of the display under the pointer, and notes the open menus.
3. Shows that picture as the overlay on that display only. Other displays stay live.
4. Cuts the chosen window, area, or whole display out of the picture. Nothing is captured again.

The menu bar item always captures live: clicking it closes any other menu first.

## Behavior

| Topic | Behavior |
|---|---|
| Moment captured | The hotkey press, not the click |
| Window mode | The window's frame, grown to include each open menu of the same app that touches it, directly or through another menu. Whatever overlaps that region is in the capture |
| Click on a menu | Picks the window the menu belongs to. A menu that touches no window of its app is captured by itself |
| Space / Esc | Unchanged |
| Pointer leaves the frozen display | The picture stays. The overlay takes the keyboard again when the pointer moves over it, so Esc works |
| Capture from the menu bar icon while frozen | Replaces the frozen capture. The menu bar of a live display stays usable |
| Label | "Frozen — press Esc to cancel", bottom center. It ignores clicks and is never in the capture |
| Settings window is active | The key is not consumed, so the recorder still receives it. This matches the global monitor |

## Design

- `Core/FrozenScreen` — the picture, its display frame, and the open menus. Pure: `picture(of:)` cuts a region, `frame(of:)` gives a window plus its menus, `window(at:in:)` hit-tests.
- `Core/OpenMenu` — frame and owner process of one menu window.
- `CapturedWindow.ownerPID` — joins a menu to its window.
- `SCShareableContentProviding.openMenus()` — `CGWindowListCopyWindowInfo`, windows at the pop-up menu level. Synchronous, so it runs before anything can change.
- `Services/KeyEventTap` — an active `CGEventTap` that consumes matching key-downs. macOS holds each key press in every app until the tap answers, so the tap runs on its own thread. Needs Accessibility, which the hotkey already needs; without it, a tap that macOS turned off stays off. If macOS refuses the tap, `HotkeyMonitor` falls back to the observing monitor, so the shortcut still works.
- `HotkeyMonitoring.apply(binding:consumesKey:)` — the view model passes the switch.
- `Services/FreezeScreenStore` — the persisted switch, read at fire time like `HotkeyActionStore`.
- `Views/FrozenBackdropView` — holds the picture and the label, with the `OverlayView` between them. The picture is layer contents, so a pointer move redraws only the highlight.

## Rejected

- **A second shortcut** — the user wants one shortcut and a new option in the same window.
- **Nine more actions** — 18 entries in one picker.
- **Freezing every display** — a call on the other display should stay live.
- **An overlay that does not take focus** — the click still closes the menu, and Esc and Space stop working.
- **A capture timer** — slower for daily use.
- **Carbon `RegisterEventHotKey`** to consume the key — would be a second registration path with its own key and modifier encoding. The tap reuses `HotkeyBinding.matches` and the permission the app already has.

## Testing

Unit tests cover the cut (including the vertical flip, scale, and clamping), the menu join, hit-testing, the store, the view model, the controller, and the overlay flow with fakes. `KeyEventTapTests` posts real key events and runs only where the test host has Accessibility permission, so CI skips it. Real menus need a manual check:

1. Native menu bar menu, context menu, and submenu, in each mode.
2. A drop-down in a web page.
3. The second display stays live while the first is frozen.
4. With the switch off, capture is live and the key reaches other apps.
5. With a real menu open under the overlay, a click on a menu item in the picture does not run the real item, and one Esc cancels the capture.
6. Accessibility turned off while Freeze Screen is on: typing in other apps still works.
