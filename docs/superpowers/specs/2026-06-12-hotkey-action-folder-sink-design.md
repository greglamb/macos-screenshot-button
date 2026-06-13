# Design: Selectable hotkey action, "to Preview" rename, and "to Folder" sink

**Date:** 2026-06-12
**Status:** Approved (brainstorming complete)
**Approach:** A — third `SinkKind` case + dedicated `FolderSink` + persisted hotkey action

## Overview

Three user-facing changes:

1. **Selectable hotkey action.** The global hotkey currently always triggers
   Area → Clipboard (hardcoded in `ScreenshotButtonApp.init`). Settings gains a
   picker so the user chooses which of the six capture actions the hotkey
   fires (Window/Area × Preview/Clipboard/Folder).
2. **Rename "… to File" → "… to Preview".** The existing file sink writes a
   temp PNG and opens it in Preview — the menu label should say what it does.
3. **New "… to Folder" sink.** Saves a timestamped PNG directly into a
   user-configured folder with no Preview, no save dialog, no prompts. A
   system notification confirms each save. Settings gains a folder chooser,
   defaulting to the user's `~/Pictures` folder.

## Goals

- One global hotkey whose action is user-selectable among all six capture
  actions; default remains Area → Clipboard (today's behavior).
- Menu shows six capture items: Window/Area to Preview, Window/Area to
  Clipboard, Window/Area to Folder.
- Folder saves are fully non-interactive; success posts a notification
  ("Screenshot saved — Saved <filename> to <folder name>").
- Save folder configurable in Settings via standard folder picker; defaults
  to `~/Pictures`.

## Non-goals (YAGNI)

- Per-action hotkeys (one F-key per action). The action is a persisted value,
  so this stays easy to add later.
- Clicking the "saved" notification to reveal the file in Finder — deferred,
  tracked in TODO.md.
- Filename pattern customization. Reuses the existing
  `ScreenshotButton-yyyy-MM-dd-HH-mm-ss.png` pattern.
- Security-scoped bookmarks. The app is not sandboxed
  (`ENABLE_APP_SANDBOX: NO`); a plain path in UserDefaults suffices.

## Section 1 — Core model

- `SinkKind` (Core/SinkKind.swift) becomes
  `enum SinkKind: String, Equatable, Sendable, Codable { case toPreview, toClipboard, toFolder }`.
  `toPreview` is the rename of `toFile`. String raw values give a stable
  persistence encoding.
- `CaptureMode` gains string raw values + `Codable` (`window`, `area`).
- New `Core/HotkeyAction.swift`:

  ```swift
  struct HotkeyAction: Hashable, Sendable, Codable {
      let mode: CaptureMode
      let sink: SinkKind
  }
  ```

  - `static let defaultAction = HotkeyAction(mode: .area, sink: .toClipboard)`
    — preserves current behavior for existing users.
  - `static let all: [HotkeyAction]` — the six combinations, ordered as the
    menu groups them (Preview pair, Clipboard pair, Folder pair).
  - `var label: String` — "Window to Preview", "Area to Clipboard", etc.
    Single source of truth for action names used by both `MenuView` and the
    Settings picker.
- No data migration: nothing about sinks is persisted today, and the existing
  hotkey *binding* storage (`areaToClipboardHotkey` key) is unchanged.

## Section 2 — Services

- **`Core/ScreenshotFilename.swift`** (pure helper): the timestamped-name
  logic (static `DateFormatter`, `en_US_POSIX`, `yyyy-MM-dd-HH-mm-ss`) moves
  out of `FileSink` so the pattern lives once.
  `static func make(at date: Date) -> String` →
  `"ScreenshotButton-<timestamp>.png"`. `FileSink` delegates to it.
- **`Services/FolderSink.swift`** — `@MainActor` struct mirroring `FileSink`:

  ```swift
  init(writer: any FileWriting = SystemFileWriter(),
       notifier: any Notifying,
       folderProvider: @escaping () -> URL = { SaveFolderStore.load(from: .standard) },
       nowProvider: @escaping () -> Date = Date.init)
  ```

  `deliver(_ image: CGImage) async throws -> URL`:
  1. `folder = folderProvider()`
  2. `try writer.createDirectory(at: folder)` (auto-creates a missing folder,
     same call `FileSink` uses)
  3. `PNGEncoder.encode(image)` → `try writer.write(data, to: url)`
  4. `notifier.post(title: "Screenshot saved to <folder.lastPathComponent>", body: <filename>)`
     — title carries the whole story; body adds the filename without
     repeating "saved" (writing-for-interfaces pass, 2026-06-12).
  5. returns the URL; any step throwing propagates to the caller.
- **`Services/SaveFolderStore.swift`** — statics, key `"saveFolderPath"`:
  - `load(from: UserDefaults) -> URL` — stored path if present, else
    `FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first`
    (falling back to the home directory if somehow absent).
  - `save(_ url: URL, to defaults: UserDefaults)` — stores `url.path`.
  - Because `FolderSink`'s default `folderProvider` reads this store at
    delivery time, a folder change in Settings applies to the next capture
    with no re-wiring.
- **`Services/HotkeyActionStore.swift`** — statics, key `"hotkeyAction"`:
  JSON-encodes `HotkeyAction`; `load` returns `.defaultAction` when absent or
  undecodable. Used by both `HotkeySettingsViewModel` (write) and the app's
  hotkey callback (read) — single knowledge source, and it breaks the
  monitor ↔ view-model construction cycle.

## Section 3 — UI

- **`MenuView`** — six capture items, labels from `HotkeyAction.label`,
  grouped by sink with dividers:
  `Window to Preview` / `Area to Preview` ‖ `Window to Clipboard` /
  `Area to Clipboard` ‖ `Window to Folder` / `Area to Folder`,
  followed by the existing Launch-at-Login / Settings… / Quit / version block.
- **`SettingsView`** (copy resolved by the writing-for-interfaces pass,
  2026-06-12):
  - Section header becomes "Capture Hotkey" (singular — there is one).
  - The F-key picker is relabeled from "Area to Clipboard" (which becomes
    false once the action is selectable) to "Hotkey"; its accessibility
    label becomes "Capture hotkey".
  - New "Action" picker (noun label, consistent with sibling labels) over
    `HotkeyAction.all`, bound to `HotkeySettingsViewModel.action`.
  - New "Saving" section: `LabeledContent("Save Folder")` showing the
    current folder name with a "Choose…" button, plus a caption
    "Where “to Folder” captures are saved." Window height grows to ~340pt.
- **`Services/FolderPicking.swift`** + **`SystemFolderPicker`** — protocol
  wrapper over `NSOpenPanel` (`canChooseDirectories = true`,
  `canChooseFiles = false`, `canCreateDirectories = true`,
  `directoryURL = current`), so the view model is testable with a fake.
  `func pickFolder(startingAt: URL) async -> URL?` (nil on cancel).
- **`ViewModels/SaveFolderViewModel.swift`** — `@Observable @MainActor`:
  exposes `folder: URL`, `choose()` (runs the picker; persists via
  `SaveFolderStore` on selection; cancel is a no-op).
- **`HotkeySettingsViewModel`** — gains `private(set) var action: HotkeyAction`
  (loaded in `init`) and `setAction(_:)` persisting via `HotkeyActionStore`.
  Key-binding behavior (apply/permission flow) is unchanged; the action picker
  never touches the monitor.
- Copy word list (from the writing-for-interfaces pass): "Preview" (the
  app, never "file"), "Clipboard", "Folder", "Hotkey" (one word),
  "Choose…" (true ellipsis), notification titles "Capture failed" /
  "Screenshot saved to <folder>".

## Section 4 — Wiring, error handling

- **`ScreenshotButtonApp.init`** — the `HotkeyMonitor` callback becomes:

  ```swift
  let hotkey = HotkeyMonitor { [overlays] in
      let action = HotkeyActionStore.load(from: .standard)
      overlays.begin(mode: action.mode, sink: action.sink)
  }
  ```

  Reading at fire time means the hotkey always reflects current Settings.
- **`CaptureController`** — gains a `folderSink: FolderSink` dependency and a
  `.toFolder` branch in `deliver(_:sink:)`. `live()` becomes
  `live(notifier: any Notifying)` so `FolderSink` can post notifications
  (the app already owns a `Notifier`).
- **Errors** — `FolderSink` throws; `OverlayManager`'s existing catch-all
  posts the "Capture failed" notification. Success feedback comes from
  `FolderSink` itself. A folder missing at save time is auto-created; an
  unwritable location surfaces as the failure notification.

## Testing (Swift Testing, fakes at protocol seams, ≥75% coverage)

| Test file | Covers |
|---|---|
| `Core/HotkeyActionTests` | labels, `all` ordering/count, Codable round-trip, default action |
| `Core/ScreenshotFilenameTests` | pattern, fixed-date determinism (cases move from FileSinkTests) |
| `Services/FolderSinkTests` | writes PNG to provided folder, creates directory, posts success notification, propagates writer/encoder errors, filename format — `FakeFileWriter`, `FakeNotifying`, fixed `nowProvider` |
| `Services/SaveFolderStoreTests` | Pictures default, save/load round-trip, garbage data falls back |
| `Services/HotkeyActionStoreTests` | default when absent, round-trip, garbage data falls back |
| `ViewModels/SaveFolderViewModelTests` | default folder, choose persists, cancel keeps current — fake `FolderPicking` |
| `ViewModels/HotkeySettingsViewModelTests` | action load/persist (existing binding tests unchanged) |
| `Session/CaptureControllerTests` | `.toFolder` routes to folder sink (existing cases renamed for `.toPreview`) |

Existing tests touching `SinkKind.toFile` are renamed mechanically.

## Documentation

- `CHANGELOG.md` — Added: hotkey action picker, "to Folder" capture options,
  save-folder setting. Changed: "… to File" renamed to "… to Preview".
- `docs/ARCHITECTURE.md` — module list (FolderSink, SaveFolderStore,
  HotkeyActionStore, FolderPicking, SaveFolderViewModel, HotkeyAction,
  ScreenshotFilename) and data-flow diagram (`.toFolder` branch; hotkey flow
  reads the persisted action).
- `README.md` — the "Use" section still says "Window to File / Clipboard"
  and "File captures open in Preview"; update for the rename and the new
  Folder options.
- `TODO.md` — deferred: clicking the "Screenshot saved" notification reveals
  the file in Finder.

## Decisions log

- One hotkey + selectable action (not per-action hotkeys) — user-confirmed.
- Folder-save success feedback: system notification — user-confirmed.
- Menu gains Window/Area to Folder items — user-confirmed.
- `SinkKind` stays payload-free; the folder URL is read from settings by the
  sink, keeping the enum trivially Codable for hotkey-action persistence.
