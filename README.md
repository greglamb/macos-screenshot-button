# ScreenshotButton

A macOS menu bar app for capturing windows, drawn regions, or a whole display to a PNG file (opened in Preview) or directly to the clipboard.

## Install

### Homebrew

```
brew tap greglamb/macos-screenshot-button-app https://github.com/greglamb/macos-screenshot-button-app
brew install --cask screenshotbutton
```

If the repository is private, set a GitHub personal access token first:

```
export HOMEBREW_GITHUB_API_TOKEN=your_token_here
brew tap greglamb/macos-screenshot-button-app https://github.com/greglamb/macos-screenshot-button-app
brew install --cask screenshotbutton
```

The token needs at least `repo` scope. Generate one at GitHub → Settings → Developer settings → Personal access tokens.

### Direct Download

Download the latest `.dmg` from [Releases](https://github.com/greglamb/macos-screenshot-button-app/releases).

## Use

1. Click the viewfinder icon in the menu bar.
2. Choose a capture action: **Window/Area/Full Screen to Preview**, **… to Clipboard**, or **… to Folder**.
3. In window mode, hover a window and click. In area mode, drag a rectangle. In full-screen mode, click the display you want.
4. Press **Space** to cycle modes mid-capture (window → area → full screen). Press **Esc** to cancel.

Set a global shortcut in Settings → Capture Hotkey: click **Record Shortcut** and press the combination you want. Esc cancels, Delete clears it. Function keys work on their own; anything else needs ⌘, ⌥, ⌃, or ⇧. The **Action** picker chooses which of the nine capture actions the shortcut runs. Global shortcuts need Accessibility permission (System Settings → Privacy & Security → Accessibility).

To capture an open menu, turn on **Freeze Screen** in the same section. The shortcut then takes a still picture of the display under the pointer, and you pick from that picture. That display looks paused until you capture or press **Esc**; other displays stay live.

Preview captures open in the Preview app. Clipboard captures paste into any app that accepts images. Folder captures save a timestamped PNG into your chosen folder (Settings → Saving; defaults to Pictures) and confirm with a notification.

## Requirements

- macOS 14 Sonoma or later
- Screen Recording permission (prompted on first capture)

## Develop

```
./bin/setup        # one-time: installs XcodeGen + xcode-build-server, generates project
./bin/regen        # after adding/removing source files
```

Build, test, and run via `xcodebuild` — no Xcode GUI required. See `docs/ARCHITECTURE.md` for the project shape.

## License

MIT — see LICENSE.
