# Selectable Hotkey Action, Preview Rename, Folder Sink — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One global hotkey with a user-selectable capture action, "… to File" renamed to "… to Preview", and a new "… to Folder" sink that silently saves PNGs to a user-chosen folder (default `~/Pictures`) with a confirmation notification.

**Architecture:** Approach A from the spec (`docs/superpowers/specs/2026-06-12-hotkey-action-folder-sink-design.md`): `SinkKind` gains a third case; a dedicated `FolderSink` mirrors `FileSink`; a `HotkeyAction` value (mode + sink) is persisted in UserDefaults and read at hotkey-fire time; Settings gains an action picker and a folder chooser. MVVM, Swift 6 strict concurrency, services behind protocols.

**Tech Stack:** Swift 6 / SwiftUI (macOS 14+), Swift Testing, XcodeGen-generated project, `xcodebuildmcp` CLI.

---

## Conventions for every task

- **Working directory:** the worktree root (`.worktrees/hotkey-action-folder-sink/`).
- **Run all tests:**
  `xcodebuildmcp macos test --project-path ScreenshotButton.xcodeproj --scheme ScreenshotButton`
  Success looks like `Overall Result: Passed` with a test count; failures list the failing test names.
- **After creating or deleting any `.swift` file**, run `./bin/regen` (regenerates `ScreenshotButton.xcodeproj` via XcodeGen — without this, xcodebuild won't see the new file). Stage `ScreenshotButton.xcodeproj/project.pbxproj` together with the new file.
- **Never `git add -A` or `git add .`** — a hook blocks it. Stage exact paths.
- **Commit messages** must be Conventional Commits, first line ≤72 chars (hook-enforced).
- A post-commit hook reminds about CHANGELOG/TODO — that is expected on Tasks 1–13; all docs land in Task 14 (same PR). Say "docs in final task" and move on.
- RED steps that add a test referencing a not-yet-existing type fail as **compile errors** — that counts as a failing test for TDD purposes. Run the suite anyway and confirm the error names the missing symbol.

---

### Task 1: Rename `SinkKind.toFile` → `.toPreview` (+ raw values), relabel menu

This is a behavior-preserving rename plus a user-visible label change. No new test (RED/GREEN doesn't apply to renames); the existing 60 tests must stay green.

**Files:**
- Modify: `ScreenshotButton/Core/SinkKind.swift`
- Modify: `ScreenshotButton/Views/MenuView.swift:23-24`
- Modify: `ScreenshotButton/Session/CaptureController.swift:58`
- Modify: `ScreenshotButton/Session/CaptureSession.swift:15`
- Modify: `ScreenshotButtonTests/Session/CaptureControllerTests.swift` (4 occurrences)
- Modify: `ScreenshotButtonTests/Session/CaptureSessionTests.swift` (all occurrences)

- [ ] **Step 1: Replace SinkKind.swift entirely**

```swift
enum SinkKind: String, Sendable, Codable {
    case toPreview
    case toClipboard
}
```

(String raw value gives a stable persistence encoding for Task 7; `Equatable` comes free. A third case is added in Task 5.)

- [ ] **Step 2: Update every `.toFile` reference**

In `ScreenshotButton/Session/CaptureController.swift` line 58: `case .toFile:` → `case .toPreview:`.
In `ScreenshotButton/Session/CaptureSession.swift` line 15: `private(set) var sink: SinkKind = .toFile` → `= .toPreview`.
In `ScreenshotButton/Views/MenuView.swift` lines 23–24:

```swift
        Button("Window to Preview") { onCaptureRequested(.window, .toPreview) }
        Button("Area to Preview") { onCaptureRequested(.area, .toPreview) }
```

In both test files, replace every `.toFile` with `.toPreview` (mechanical; `grep -rn "toFile" ScreenshotButtonTests/` must come back empty afterwards). Also update the test display name on `CaptureControllerTests.swift:20` from `"commitWindow with file sink writes a file and returns to idle"` to `"commitWindow with preview sink writes a file and returns to idle"`.

- [ ] **Step 3: Run all tests**

Run: `xcodebuildmcp macos test --project-path ScreenshotButton.xcodeproj --scheme ScreenshotButton`
Expected: PASS — 60 tests, 0 failures. Also: `grep -rn "toFile" ScreenshotButton/ ScreenshotButtonTests/` returns nothing.

- [ ] **Step 4: Commit**

```bash
git add ScreenshotButton/Core/SinkKind.swift ScreenshotButton/Views/MenuView.swift ScreenshotButton/Session/CaptureController.swift ScreenshotButton/Session/CaptureSession.swift ScreenshotButtonTests/Session/CaptureControllerTests.swift ScreenshotButtonTests/Session/CaptureSessionTests.swift
git commit -m 'feat: rename "to File" capture actions to "to Preview"'
```

---

### Task 2: Extract `ScreenshotFilename` from `FileSink`

**Files:**
- Create: `ScreenshotButton/Core/ScreenshotFilename.swift`
- Modify: `ScreenshotButton/Services/FileSink.swift`
- Test: `ScreenshotButtonTests/Core/ScreenshotFilenameTests.swift`

- [ ] **Step 1: Write the failing test**

Create `ScreenshotButtonTests/Core/ScreenshotFilenameTests.swift`:

```swift
import Foundation
import Testing

@testable import ScreenshotButton

@Suite("ScreenshotFilename")
struct ScreenshotFilenameTests {
    @Test("Formats as ScreenshotButton-yyyy-MM-dd-HH-mm-ss.png")
    func formatsTimestampedName() {
        let name = ScreenshotFilename.make(at: Date(timeIntervalSince1970: 1_700_000_000))
        #expect(name.hasPrefix("ScreenshotButton-"))
        #expect(name.hasSuffix(".png"))
        // "ScreenshotButton-" (17) + "yyyy-MM-dd-HH-mm-ss" (19) + ".png" (4)
        #expect(name.count == 40)
    }

    @Test("Same instant always produces the same name")
    func deterministicForFixedDate() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(ScreenshotFilename.make(at: date) == ScreenshotFilename.make(at: date))
    }
}
```

(The formatter uses the local time zone, so the test asserts shape, not an exact string.)

- [ ] **Step 2: Regenerate project, run tests, verify failure**

Run: `./bin/regen` then the test command.
Expected: FAIL — compile error `cannot find 'ScreenshotFilename' in scope`.

- [ ] **Step 3: Create the helper and make FileSink delegate to it**

Create `ScreenshotButton/Core/ScreenshotFilename.swift`:

```swift
import Foundation

enum ScreenshotFilename {
    // DateFormatter (not Date.FormatStyle) is intentional here: the
    // filename-safe `yyyy-MM-dd-HH-mm-ss` pattern with dash separators
    // isn't cleanly expressible via FormatStyle (default separators
    // include `/` and `:`). Cached as a static to avoid allocating per
    // call; `en_US_POSIX` locks the digits to ASCII regardless of the
    // user's locale.
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd-HH-mm-ss"
        f.timeZone = .current
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    static func make(at date: Date) -> String {
        "ScreenshotButton-\(formatter.string(from: date)).png"
    }
}
```

In `ScreenshotButton/Services/FileSink.swift`: delete the `filenameFormatter` static (lines 8–20, including the comment — it moved to the helper) and replace the `url` construction in `deliver` with:

```swift
        let url = folder.appendingPathComponent(ScreenshotFilename.make(at: nowProvider()))
```

- [ ] **Step 4: Run all tests**

Expected: PASS — 62 tests (60 + 2 new), 0 failures.

- [ ] **Step 5: Commit**

```bash
git add ScreenshotButton/Core/ScreenshotFilename.swift ScreenshotButton/Services/FileSink.swift ScreenshotButtonTests/Core/ScreenshotFilenameTests.swift ScreenshotButton.xcodeproj/project.pbxproj
git commit -m "refactor: extract ScreenshotFilename helper from FileSink"
```

---

### Task 3: `SaveFolderStore` (UserDefaults-backed save folder, Pictures default)

**Files:**
- Create: `ScreenshotButton/Services/SaveFolderStore.swift`
- Test: `ScreenshotButtonTests/Services/SaveFolderStoreTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `ScreenshotButtonTests/Services/SaveFolderStoreTests.swift`:

```swift
import Foundation
import Testing

@testable import ScreenshotButton

@Suite("SaveFolderStore")
struct SaveFolderStoreTests {
    private static func ephemeralDefaults() -> UserDefaults {
        UserDefaults(suiteName: UUID().uuidString)!
    }

    @Test("Defaults to the user's Pictures folder when nothing is saved")
    func defaultsToPictures() throws {
        let pictures = try #require(
            FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first)
        #expect(SaveFolderStore.load(from: Self.ephemeralDefaults()) == pictures)
    }

    @Test("Save then load round-trips the folder")
    func saveLoadRoundTrip() {
        let defaults = Self.ephemeralDefaults()
        let folder = URL(fileURLWithPath: "/Users/test/Shots", isDirectory: true)
        SaveFolderStore.save(folder, to: defaults)
        #expect(SaveFolderStore.load(from: defaults) == folder)
    }

    @Test("Non-string garbage under the key falls back to the default folder")
    func garbageFallsBackToDefault() {
        let defaults = Self.ephemeralDefaults()
        defaults.set(Data([0x00, 0xFF]), forKey: SaveFolderStore.defaultsKey)
        #expect(SaveFolderStore.load(from: defaults) == SaveFolderStore.defaultFolder())
    }
}
```

- [ ] **Step 2: Regenerate project, run tests, verify failure**

Run: `./bin/regen` then the test command.
Expected: FAIL — compile error `cannot find 'SaveFolderStore' in scope`.

- [ ] **Step 3: Write the implementation**

Create `ScreenshotButton/Services/SaveFolderStore.swift`:

```swift
import Foundation

/// Where "… to Folder" captures land. A plain path in UserDefaults is
/// sufficient — the app is not sandboxed, so no security-scoped bookmarks.
enum SaveFolderStore {
    static let defaultsKey = "saveFolderPath"

    static func load(from defaults: UserDefaults) -> URL {
        guard let path = defaults.string(forKey: defaultsKey) else {
            return defaultFolder()
        }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    static func save(_ folder: URL, to defaults: UserDefaults) {
        defaults.set(folder.path, forKey: defaultsKey)
    }

    static func defaultFolder() -> URL {
        FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
    }
}
```

- [ ] **Step 4: Run all tests**

Expected: PASS — 65 tests, 0 failures.

- [ ] **Step 5: Commit**

```bash
git add ScreenshotButton/Services/SaveFolderStore.swift ScreenshotButtonTests/Services/SaveFolderStoreTests.swift ScreenshotButton.xcodeproj/project.pbxproj
git commit -m "feat: add SaveFolderStore with Pictures default"
```

---

### Task 4: `FolderSink` (silent save + notification)

**Files:**
- Create: `ScreenshotButton/Services/FolderSink.swift`
- Modify: `ScreenshotButtonTests/Fakes/FakeFileWriter.swift` (add error injection)
- Test: `ScreenshotButtonTests/Services/FolderSinkTests.swift`

- [ ] **Step 1: Add error injection to FakeFileWriter**

Replace `ScreenshotButtonTests/Fakes/FakeFileWriter.swift` with:

```swift
import Foundation

@testable import ScreenshotButton

@MainActor
final class FakeFileWriter: FileWriting {
    struct StubError: Error {}

    var writtenURL: URL?
    var writtenData: Data?
    var createdDirectories: [URL] = []
    var writeError: Error?

    nonisolated init() {}

    func write(_ data: Data, to url: URL) throws {
        if let writeError { throw writeError }
        writtenURL = url
        writtenData = data
    }
    func createDirectory(at url: URL) throws {
        createdDirectories.append(url)
    }
}
```

(Existing tests are unaffected: `writeError` defaults to nil.)

- [ ] **Step 2: Write the failing tests**

Create `ScreenshotButtonTests/Services/FolderSinkTests.swift`:

```swift
import CoreGraphics
import Foundation
import Testing

@testable import ScreenshotButton

@MainActor
@Suite("FolderSink")
struct FolderSinkTests {
    private static let folder = URL(fileURLWithPath: "/tmp/FolderSinkTests", isDirectory: true)
    private static let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeSink(
        writer: FakeFileWriter = FakeFileWriter(),
        notifier: FakeNotifying = FakeNotifying()
    ) -> FolderSink {
        FolderSink(
            writer: writer,
            notifier: notifier,
            folderProvider: { Self.folder },
            nowProvider: { Self.fixedDate }
        )
    }

    @Test("Writes a timestamped PNG into the configured folder")
    func writesTimestampedPngIntoFolder() throws {
        let writer = FakeFileWriter()
        let sink = makeSink(writer: writer)

        let url = try sink.deliver(FakeScreenshotManager.makeDummy())

        #expect(writer.writtenURL == url)
        #expect(url.deletingLastPathComponent().path == Self.folder.path)
        #expect(url.lastPathComponent == ScreenshotFilename.make(at: Self.fixedDate))
        #expect(writer.writtenData?.isEmpty == false)
    }

    @Test("Creates the destination folder before writing")
    func createsDestinationFolder() throws {
        let writer = FakeFileWriter()
        let sink = makeSink(writer: writer)

        _ = try sink.deliver(FakeScreenshotManager.makeDummy())

        #expect(writer.createdDirectories == [Self.folder])
    }

    @Test("Posts one notification naming the folder and the file")
    func postsSuccessNotification() throws {
        let notifier = FakeNotifying()
        let sink = makeSink(notifier: notifier)

        let url = try sink.deliver(FakeScreenshotManager.makeDummy())

        #expect(notifier.posts == [
            RecordedPost(
                title: "Screenshot saved to FolderSinkTests",
                body: url.lastPathComponent)
        ])
    }

    @Test("Write failure propagates and posts no notification")
    func writeFailurePropagatesWithoutNotification() {
        let writer = FakeFileWriter()
        writer.writeError = FakeFileWriter.StubError()
        let notifier = FakeNotifying()
        let sink = makeSink(writer: writer, notifier: notifier)

        #expect(throws: FakeFileWriter.StubError.self) {
            try sink.deliver(FakeScreenshotManager.makeDummy())
        }
        #expect(notifier.posts.isEmpty)
    }
}
```

- [ ] **Step 3: Regenerate project, run tests, verify failure**

Run: `./bin/regen` then the test command.
Expected: FAIL — compile error `cannot find 'FolderSink' in scope`.

- [ ] **Step 4: Write the implementation**

Create `ScreenshotButton/Services/FolderSink.swift`:

```swift
import CoreGraphics
import Foundation

/// Saves captures straight into the user's configured folder — no Preview,
/// no dialogs. Success is confirmed with a notification; failures throw and
/// surface through the caller's capture-failure path.
@MainActor
struct FolderSink {
    let writer: any FileWriting
    let notifier: any Notifying
    let folderProvider: () -> URL
    let nowProvider: () -> Date

    init(
        writer: any FileWriting = SystemFileWriter(),
        notifier: any Notifying,
        folderProvider: @escaping () -> URL = { SaveFolderStore.load(from: .standard) },
        nowProvider: @escaping () -> Date = Date.init
    ) {
        self.writer = writer
        self.notifier = notifier
        self.folderProvider = folderProvider
        self.nowProvider = nowProvider
    }

    @discardableResult
    func deliver(_ image: CGImage) throws -> URL {
        let folder = folderProvider()
        try writer.createDirectory(at: folder)
        let url = folder.appendingPathComponent(ScreenshotFilename.make(at: nowProvider()))
        let data = try PNGEncoder.encode(image)
        try writer.write(data, to: url)
        notifier.post(
            title: "Screenshot saved to \(folder.lastPathComponent)",
            body: url.lastPathComponent
        )
        return url
    }
}
```

(Unlike `FileSink.deliver`, this is not `async` — nothing here awaits.)

- [ ] **Step 5: Run all tests**

Expected: PASS — 69 tests, 0 failures.

- [ ] **Step 6: Commit**

```bash
git add ScreenshotButton/Services/FolderSink.swift ScreenshotButtonTests/Services/FolderSinkTests.swift ScreenshotButtonTests/Fakes/FakeFileWriter.swift ScreenshotButton.xcodeproj/project.pbxproj
git commit -m "feat: add FolderSink for silent saves to a folder"
```

---

### Task 5: `.toFolder` case + CaptureController routing + app wiring

**Files:**
- Modify: `ScreenshotButton/Core/SinkKind.swift`
- Modify: `ScreenshotButton/Session/CaptureController.swift`
- Modify: `ScreenshotButton/ScreenshotButtonApp.swift`
- Test: `ScreenshotButtonTests/Session/CaptureControllerTests.swift`

- [ ] **Step 1: Write the failing test**

In `ScreenshotButtonTests/Session/CaptureControllerTests.swift`, add this test inside the suite, and replace the existing `makeController` helper with the version below (existing tests keep compiling — new parameters are defaulted):

```swift
    @Test(
        "commitArea with folder sink writes into the folder and notifies",
        .timeLimit(.minutes(1)))
    func commitAreaWithFolderSinkWritesAndNotifies() async throws {
        let folderWriter = FakeFileWriter()
        let notifier = FakeNotifying()
        let c = makeController(folderWriter: folderWriter, notifier: notifier)
        c.start(mode: .area, sink: .toFolder)

        try await c.commitArea(CGRect(x: 0, y: 0, width: 10, height: 10), displayID: 1)

        #expect(folderWriter.writtenURL?.deletingLastPathComponent().path == "/tmp/CaptureControllerTests")
        #expect(notifier.posts.count == 1)
        #expect(c.session.state == .idle)
    }

    private func makeController(
        fileWriter: FakeFileWriter = FakeFileWriter(),
        previewOpener: FakePreviewOpener = FakePreviewOpener(),
        pasteboard: FakePasteboard = FakePasteboard(),
        folderWriter: FakeFileWriter = FakeFileWriter(),
        notifier: FakeNotifying = FakeNotifying()
    ) -> CaptureController {
        CaptureController(
            enumerator: FakeSCShareableContent(result: .success([])),
            capturer: Capturer(manager: FakeScreenshotManager()),
            fileSink: FileSink(
                writer: fileWriter,
                opener: previewOpener,
                nowProvider: { Date(timeIntervalSince1970: 0) },
                tempDirectoryProvider: { URL(fileURLWithPath: NSTemporaryDirectory()) }
            ),
            clipboardSink: ClipboardSink(pasteboard: pasteboard),
            folderSink: FolderSink(
                writer: folderWriter,
                notifier: notifier,
                folderProvider: { URL(fileURLWithPath: "/tmp/CaptureControllerTests", isDirectory: true) },
                nowProvider: { Date(timeIntervalSince1970: 0) }
            )
        )
    }
```

- [ ] **Step 2: Run tests, verify failure**

Expected: FAIL — compile errors: `type 'SinkKind' has no member 'toFolder'` and no `folderSink` parameter on `CaptureController.init`.

- [ ] **Step 3: Implement**

`ScreenshotButton/Core/SinkKind.swift` — add the case:

```swift
enum SinkKind: String, Sendable, Codable {
    case toPreview
    case toClipboard
    case toFolder
}
```

`ScreenshotButton/Session/CaptureController.swift` — add the stored property, init parameter, and deliver branch:

```swift
    private let folderSink: FolderSink
```

```swift
    init(
        enumerator: any SCShareableContentProviding,
        capturer: Capturer,
        fileSink: FileSink,
        clipboardSink: ClipboardSink,
        folderSink: FolderSink
    ) {
        self.enumerator = enumerator
        self.capturer = capturer
        self.fileSink = fileSink
        self.clipboardSink = clipboardSink
        self.folderSink = folderSink
    }
```

```swift
    private func deliver(_ image: CGImage, sink: SinkKind) async throws {
        switch sink {
        case .toPreview:
            _ = try await fileSink.deliver(image)
        case .toClipboard:
            clipboardSink.deliver(image)
        case .toFolder:
            _ = try folderSink.deliver(image)
        }
    }
```

`ScreenshotButton/ScreenshotButtonApp.swift` — `live()` needs the notifier, and the app's `notifier` property must be constructible before use in `init`. Change the property declaration (line 11) and the start of `init` (lines 13–14) to:

```swift
    private let notifier: Notifier

    init() {
        let notifier = Notifier()
        self.notifier = notifier
        let controller = CaptureController.live(notifier: notifier)
```

and the `live()` factory at the bottom of the file to:

```swift
extension CaptureController {
    @MainActor
    static func live(notifier: any Notifying) -> CaptureController {
        CaptureController(
            enumerator: WindowEnumerator(),
            capturer: Capturer(manager: SCScreenshotManagerAdapter()),
            fileSink: FileSink(),
            clipboardSink: ClipboardSink(),
            folderSink: FolderSink(notifier: notifier)
        )
    }
}
```

(The rest of `init` — `OverlayManager(controller:notifier:)`, `HotkeySettingsViewModel(... notifier: notifier)` — keeps working with the local `notifier`.)

- [ ] **Step 4: Run all tests**

Expected: PASS — 70 tests, 0 failures.

- [ ] **Step 5: Commit**

```bash
git add ScreenshotButton/Core/SinkKind.swift ScreenshotButton/Session/CaptureController.swift ScreenshotButton/ScreenshotButtonApp.swift ScreenshotButtonTests/Session/CaptureControllerTests.swift
git commit -m "feat: route .toFolder captures through FolderSink"
```

---

### Task 6: `HotkeyAction` value type

**Files:**
- Create: `ScreenshotButton/Core/HotkeyAction.swift`
- Modify: `ScreenshotButton/Core/CaptureMode.swift`
- Test: `ScreenshotButtonTests/Core/HotkeyActionTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `ScreenshotButtonTests/Core/HotkeyActionTests.swift`:

```swift
import Foundation
import Testing

@testable import ScreenshotButton

@Suite("HotkeyAction")
struct HotkeyActionTests {
    @Test("Default action is Area to Clipboard (pre-existing hotkey behavior)")
    func defaultActionIsAreaToClipboard() {
        #expect(HotkeyAction.defaultAction == HotkeyAction(mode: .area, sink: .toClipboard))
    }

    @Test("all lists the six actions grouped by sink, window before area")
    func allActionsOrderedLikeTheMenu() {
        #expect(HotkeyAction.all == [
            HotkeyAction(mode: .window, sink: .toPreview),
            HotkeyAction(mode: .area, sink: .toPreview),
            HotkeyAction(mode: .window, sink: .toClipboard),
            HotkeyAction(mode: .area, sink: .toClipboard),
            HotkeyAction(mode: .window, sink: .toFolder),
            HotkeyAction(mode: .area, sink: .toFolder),
        ])
    }

    @Test(
        "Labels read 'Mode to Destination'",
        arguments: zip(HotkeyAction.all, [
            "Window to Preview", "Area to Preview",
            "Window to Clipboard", "Area to Clipboard",
            "Window to Folder", "Area to Folder",
        ]))
    func labelReadsModeToDestination(action: HotkeyAction, expected: String) {
        #expect(action.label == expected)
    }

    @Test("Codable round-trip preserves every action")
    func codableRoundTrip() throws {
        for action in HotkeyAction.all {
            let data = try JSONEncoder().encode(action)
            let decoded = try JSONDecoder().decode(HotkeyAction.self, from: data)
            #expect(decoded == action)
        }
    }
}
```

- [ ] **Step 2: Regenerate project, run tests, verify failure**

Run: `./bin/regen` then the test command.
Expected: FAIL — compile error `cannot find 'HotkeyAction' in scope`.

- [ ] **Step 3: Implement**

Replace `ScreenshotButton/Core/CaptureMode.swift` (raw values make it Codable for persistence inside `HotkeyAction`):

```swift
enum CaptureMode: String, Sendable, Codable {
    case window
    case area
}
```

Create `ScreenshotButton/Core/HotkeyAction.swift`:

```swift
/// One of the six capture actions (mode × sink). Persisted as the action the
/// global hotkey performs; also the single source of truth for the
/// user-facing action names shown in the menu and in Settings.
struct HotkeyAction: Hashable, Sendable, Codable {
    let mode: CaptureMode
    let sink: SinkKind

    /// Matches the hotkey behavior that shipped before the action was
    /// selectable, so existing users see no change.
    static let defaultAction = HotkeyAction(mode: .area, sink: .toClipboard)

    /// All six actions, grouped by sink in menu order.
    static let all: [HotkeyAction] = [
        HotkeyAction(mode: .window, sink: .toPreview),
        HotkeyAction(mode: .area, sink: .toPreview),
        HotkeyAction(mode: .window, sink: .toClipboard),
        HotkeyAction(mode: .area, sink: .toClipboard),
        HotkeyAction(mode: .window, sink: .toFolder),
        HotkeyAction(mode: .area, sink: .toFolder),
    ]

    var label: String {
        let modeName: String
        switch mode {
        case .window: modeName = "Window"
        case .area: modeName = "Area"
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
```

- [ ] **Step 4: Run all tests**

Expected: PASS — 0 failures (the parameterized label test expands to 6 cases, so the total grows by 9 to 79).

- [ ] **Step 5: Commit**

```bash
git add ScreenshotButton/Core/HotkeyAction.swift ScreenshotButton/Core/CaptureMode.swift ScreenshotButtonTests/Core/HotkeyActionTests.swift ScreenshotButton.xcodeproj/project.pbxproj
git commit -m "feat: add HotkeyAction value for the six capture actions"
```

---

### Task 7: `HotkeyActionStore` persistence

**Files:**
- Create: `ScreenshotButton/Services/HotkeyActionStore.swift`
- Test: `ScreenshotButtonTests/Services/HotkeyActionStoreTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `ScreenshotButtonTests/Services/HotkeyActionStoreTests.swift`:

```swift
import Foundation
import Testing

@testable import ScreenshotButton

@Suite("HotkeyActionStore")
struct HotkeyActionStoreTests {
    private static func ephemeralDefaults() -> UserDefaults {
        UserDefaults(suiteName: UUID().uuidString)!
    }

    @Test("Nothing saved loads the default action")
    func absentLoadsDefault() {
        #expect(HotkeyActionStore.load(from: Self.ephemeralDefaults()) == .defaultAction)
    }

    @Test("Save then load round-trips every action")
    func saveLoadRoundTrip() {
        let defaults = Self.ephemeralDefaults()
        for action in HotkeyAction.all {
            HotkeyActionStore.save(action, to: defaults)
            #expect(HotkeyActionStore.load(from: defaults) == action)
        }
    }

    @Test("Corrupted data loads the default action")
    func corruptedDataLoadsDefault() {
        let defaults = Self.ephemeralDefaults()
        defaults.set(Data([0x00, 0xFF, 0xFE]), forKey: HotkeyActionStore.defaultsKey)
        #expect(HotkeyActionStore.load(from: defaults) == .defaultAction)
    }
}
```

- [ ] **Step 2: Regenerate project, run tests, verify failure**

Run: `./bin/regen` then the test command.
Expected: FAIL — compile error `cannot find 'HotkeyActionStore' in scope`.

- [ ] **Step 3: Implement**

Create `ScreenshotButton/Services/HotkeyActionStore.swift`:

```swift
import Foundation

/// Persists which capture action the global hotkey performs. Read by both
/// HotkeySettingsViewModel (Settings UI) and the hotkey callback in
/// ScreenshotButtonApp (at fire time) — keeping the knowledge in one place
/// and avoiding a monitor ↔ view-model construction cycle.
enum HotkeyActionStore {
    static let defaultsKey = "hotkeyAction"

    static func load(from defaults: UserDefaults) -> HotkeyAction {
        guard let data = defaults.data(forKey: defaultsKey),
              let action = try? JSONDecoder().decode(HotkeyAction.self, from: data)
        else { return .defaultAction }
        return action
    }

    static func save(_ action: HotkeyAction, to defaults: UserDefaults) {
        guard let data = try? JSONEncoder().encode(action) else { return }
        defaults.set(data, forKey: defaultsKey)
    }
}
```

- [ ] **Step 4: Run all tests**

Expected: PASS — all tests, 0 failures.

- [ ] **Step 5: Commit**

```bash
git add ScreenshotButton/Services/HotkeyActionStore.swift ScreenshotButtonTests/Services/HotkeyActionStoreTests.swift ScreenshotButton.xcodeproj/project.pbxproj
git commit -m "feat: add HotkeyActionStore persistence"
```

---

### Task 8: Expose the action on `HotkeySettingsViewModel`

**Files:**
- Modify: `ScreenshotButton/ViewModels/HotkeySettingsViewModel.swift`
- Test: `ScreenshotButtonTests/ViewModels/HotkeySettingsViewModelTests.swift`

- [ ] **Step 1: Write the failing tests**

Add to `ScreenshotButtonTests/ViewModels/HotkeySettingsViewModelTests.swift` (inside the suite; the file's existing `ephemeralDefaults()` helper and fakes are reused):

```swift
    @Test("Fresh defaults start with the default hotkey action")
    func freshDefaultsHasDefaultAction() {
        let vm = HotkeySettingsViewModel(
            monitor: FakeHotkeyMonitor(),
            defaults: Self.ephemeralDefaults(),
            opener: FakeURLOpener(),
            notifier: FakeNotifying()
        )
        #expect(vm.action == .defaultAction)
    }

    @Test("A persisted action is loaded on init")
    func loadsPersistedAction() {
        let defaults = Self.ephemeralDefaults()
        let windowToFolder = HotkeyAction(mode: .window, sink: .toFolder)
        HotkeyActionStore.save(windowToFolder, to: defaults)

        let vm = HotkeySettingsViewModel(
            monitor: FakeHotkeyMonitor(),
            defaults: defaults,
            opener: FakeURLOpener(),
            notifier: FakeNotifying()
        )

        #expect(vm.action == windowToFolder)
    }

    @Test("setAction persists and updates without touching the monitor")
    func setActionPersistsAndUpdates() {
        let monitor = FakeHotkeyMonitor()
        let defaults = Self.ephemeralDefaults()
        let vm = HotkeySettingsViewModel(
            monitor: monitor,
            defaults: defaults,
            opener: FakeURLOpener(),
            notifier: FakeNotifying()
        )
        let areaToFolder = HotkeyAction(mode: .area, sink: .toFolder)

        vm.setAction(areaToFolder)

        #expect(vm.action == areaToFolder)
        #expect(HotkeyActionStore.load(from: defaults) == areaToFolder)
        #expect(monitor.applyCalls.isEmpty)
    }
```

- [ ] **Step 2: Run tests, verify failure**

Expected: FAIL — compile error `value of type 'HotkeySettingsViewModel' has no member 'action'`.

- [ ] **Step 3: Implement**

In `ScreenshotButton/ViewModels/HotkeySettingsViewModel.swift`:

Add below `private(set) var permissionDenied: Bool = false`:

```swift
    private(set) var action: HotkeyAction
```

Add at the end of `init`, after `self.binding = Self.load(from: defaults)`:

```swift
        self.action = HotkeyActionStore.load(from: defaults)
```

Add after `setBinding(_:)`:

```swift
    /// The action picker never touches the monitor — which key fires is a
    /// separate concern from what it does when fired.
    func setAction(_ new: HotkeyAction) {
        HotkeyActionStore.save(new, to: defaults)
        action = new
    }
```

- [ ] **Step 4: Run all tests**

Expected: PASS — all tests, 0 failures.

- [ ] **Step 5: Commit**

```bash
git add ScreenshotButton/ViewModels/HotkeySettingsViewModel.swift ScreenshotButtonTests/ViewModels/HotkeySettingsViewModelTests.swift
git commit -m "feat: expose hotkey action on HotkeySettingsViewModel"
```

---

### Task 9: Hotkey fires the configured action

No unit test — `ScreenshotButtonApp` is the unconverted `@main` shell; the store it reads is fully tested (Task 7). Behavior is verified in Task 13.

**Files:**
- Modify: `ScreenshotButton/ScreenshotButtonApp.swift:16-18`

- [ ] **Step 1: Replace the hardcoded callback**

```swift
        let hotkey = HotkeyMonitor { [overlays] in
            let action = HotkeyActionStore.load(from: .standard)
            overlays.begin(mode: action.mode, sink: action.sink)
        }
```

(Reading at fire time means a Settings change applies to the very next press.)

- [ ] **Step 2: Run all tests (compile check + no regressions)**

Expected: PASS — all tests, 0 failures.

- [ ] **Step 3: Commit**

```bash
git add ScreenshotButton/ScreenshotButtonApp.swift
git commit -m "feat: hotkey fires the configured capture action"
```

---

### Task 10: Menu gains the Folder pair

No unit test — `MenuView` has no view tests (project convention); labels come from the tested `HotkeyAction.label`. Verified visually in Task 13.

**Files:**
- Modify: `ScreenshotButton/Views/MenuView.swift`

- [ ] **Step 1: Replace the four buttons with six, via a helper**

Replace lines 23–27 of `MenuView.swift` (the four capture `Button`s and the `Divider()` between them) with:

```swift
        captureButton(HotkeyAction(mode: .window, sink: .toPreview))
        captureButton(HotkeyAction(mode: .area, sink: .toPreview))
        Divider()
        captureButton(HotkeyAction(mode: .window, sink: .toClipboard))
        captureButton(HotkeyAction(mode: .area, sink: .toClipboard))
        Divider()
        captureButton(HotkeyAction(mode: .window, sink: .toFolder))
        captureButton(HotkeyAction(mode: .area, sink: .toFolder))
```

and add this helper below `body` (above `versionString`):

```swift
    private func captureButton(_ action: HotkeyAction) -> some View {
        Button(action.label) { onCaptureRequested(action.mode, action.sink) }
    }
```

The `Divider()` that previously followed the clipboard pair (before the Launch at Login toggle) stays.

- [ ] **Step 2: Run all tests (compile check + no regressions)**

Expected: PASS — all tests, 0 failures.

- [ ] **Step 3: Commit**

```bash
git add ScreenshotButton/Views/MenuView.swift
git commit -m "feat: add Window/Area to Folder menu items"
```

---

### Task 11: `FolderPicking` + `SystemFolderPicker` + `SaveFolderViewModel`

**Files:**
- Create: `ScreenshotButton/Services/FolderPicking.swift`
- Create: `ScreenshotButton/Services/SystemFolderPicker.swift`
- Create: `ScreenshotButton/ViewModels/SaveFolderViewModel.swift`
- Create: `ScreenshotButtonTests/Fakes/FakeFolderPicker.swift`
- Test: `ScreenshotButtonTests/ViewModels/SaveFolderViewModelTests.swift`

- [ ] **Step 1: Write the fake and the failing tests**

Create `ScreenshotButtonTests/Fakes/FakeFolderPicker.swift`:

```swift
import Foundation

@testable import ScreenshotButton

@MainActor
final class FakeFolderPicker: FolderPicking {
    var result: URL?
    var receivedStart: URL?

    nonisolated init() {}

    func pickFolder(startingAt current: URL) async -> URL? {
        receivedStart = current
        return result
    }
}
```

Create `ScreenshotButtonTests/ViewModels/SaveFolderViewModelTests.swift`:

```swift
import Foundation
import Testing

@testable import ScreenshotButton

@MainActor
@Suite("SaveFolderViewModel")
struct SaveFolderViewModelTests {
    private static func ephemeralDefaults() -> UserDefaults {
        UserDefaults(suiteName: UUID().uuidString)!
    }

    @Test("Starts with the stored folder, or the Pictures default")
    func startsWithStoredFolder() {
        let defaults = Self.ephemeralDefaults()
        let custom = URL(fileURLWithPath: "/Users/test/Shots", isDirectory: true)
        SaveFolderStore.save(custom, to: defaults)

        let vm = SaveFolderViewModel(picker: FakeFolderPicker(), defaults: defaults)

        #expect(vm.folder == custom)
        #expect(vm.folderDisplayName == "Shots")
    }

    @Test("Fresh defaults start at the Pictures folder")
    func freshDefaultsStartAtPictures() {
        let vm = SaveFolderViewModel(
            picker: FakeFolderPicker(), defaults: Self.ephemeralDefaults())
        #expect(vm.folder == SaveFolderStore.defaultFolder())
    }

    @Test("Choosing a folder persists it and updates the property")
    func choosePersistsSelection() async {
        let defaults = Self.ephemeralDefaults()
        let picker = FakeFolderPicker()
        let picked = URL(fileURLWithPath: "/Users/test/Captures", isDirectory: true)
        picker.result = picked
        let vm = SaveFolderViewModel(picker: picker, defaults: defaults)
        let before = vm.folder

        await vm.choose()

        #expect(vm.folder == picked)
        #expect(SaveFolderStore.load(from: defaults) == picked)
        #expect(picker.receivedStart == before)
    }

    @Test("Cancelling the picker keeps the current folder and persists nothing")
    func cancelKeepsCurrentFolder() async {
        let defaults = Self.ephemeralDefaults()
        let picker = FakeFolderPicker()
        picker.result = nil
        let vm = SaveFolderViewModel(picker: picker, defaults: defaults)
        let before = vm.folder

        await vm.choose()

        #expect(vm.folder == before)
        #expect(defaults.string(forKey: SaveFolderStore.defaultsKey) == nil)
    }
}
```

- [ ] **Step 2: Regenerate project, run tests, verify failure**

Run: `./bin/regen` then the test command.
Expected: FAIL — compile error `cannot find type 'FolderPicking' in scope`.

- [ ] **Step 3: Implement the three production files**

Create `ScreenshotButton/Services/FolderPicking.swift`:

```swift
import Foundation

@MainActor
protocol FolderPicking {
    /// Presents a folder chooser anchored at `current`. Returns the chosen
    /// folder, or nil if the user cancels.
    func pickFolder(startingAt current: URL) async -> URL?
}
```

Create `ScreenshotButton/Services/SystemFolderPicker.swift`:

```swift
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
        let response = await panel.begin()
        return response == .OK ? panel.url : nil
    }
}
```

Create `ScreenshotButton/ViewModels/SaveFolderViewModel.swift`:

```swift
import Foundation
import Observation

@Observable
@MainActor
final class SaveFolderViewModel {
    private(set) var folder: URL

    private let picker: any FolderPicking
    private let defaults: UserDefaults

    init(picker: any FolderPicking = SystemFolderPicker(),
         defaults: UserDefaults = .standard) {
        self.picker = picker
        self.defaults = defaults
        self.folder = SaveFolderStore.load(from: defaults)
    }

    var folderDisplayName: String { folder.lastPathComponent }

    func choose() async {
        guard let picked = await picker.pickFolder(startingAt: folder) else { return }
        SaveFolderStore.save(picked, to: defaults)
        folder = picked
    }
}
```

- [ ] **Step 4: Run all tests**

Expected: PASS — all tests, 0 failures.

- [ ] **Step 5: Commit**

```bash
git add ScreenshotButton/Services/FolderPicking.swift ScreenshotButton/Services/SystemFolderPicker.swift ScreenshotButton/ViewModels/SaveFolderViewModel.swift ScreenshotButtonTests/Fakes/FakeFolderPicker.swift ScreenshotButtonTests/ViewModels/SaveFolderViewModelTests.swift ScreenshotButton.xcodeproj/project.pbxproj
git commit -m "feat: add SaveFolderViewModel and folder picker service"
```

---

### Task 12: Settings UI — action picker, relabels, Saving section

No unit test — view-only changes over tested view models; verified in Task 13. Copy follows the spec's writing-for-interfaces decisions exactly.

**Files:**
- Modify: `ScreenshotButton/Views/SettingsView.swift`
- Modify: `ScreenshotButton/ScreenshotButtonApp.swift`

- [ ] **Step 1: Replace SettingsView.swift**

```swift
import SwiftUI

struct SettingsView: View {
    @Bindable var viewModel: HotkeySettingsViewModel
    @Bindable var saveFolderViewModel: SaveFolderViewModel

    var body: some View {
        Form {
            Section("Capture Hotkey") {
                Picker("Hotkey", selection: bindingForPicker) {
                    Text("None").tag(HotkeyBinding?.none)
                    ForEach(HotkeyBinding.allFKeys, id: \.self) { key in
                        Text(key.label).tag(HotkeyBinding?.some(key))
                    }
                }
                .pickerStyle(.menu)
                .accessibilityLabel("Capture hotkey")

                Picker("Action", selection: actionBinding) {
                    ForEach(HotkeyAction.all, id: \.self) { action in
                        Text(action.label).tag(action)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityLabel("Hotkey action")

                if viewModel.permissionDenied {
                    LabeledContent {
                        Button("Open Settings") {
                            viewModel.openAccessibilitySettings()
                        }
                    } label: {
                        Text("Accessibility is required for global hotkeys.")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("Saving") {
                LabeledContent("Save Folder") {
                    HStack {
                        Text(saveFolderViewModel.folderDisplayName)
                            .foregroundStyle(.secondary)
                        Button("Choose…") {
                            Task { await saveFolderViewModel.choose() }
                        }
                    }
                }
                .accessibilityLabel("Save folder")

                Text("Where “to Folder” captures are saved.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                Text("Tip: macOS may map F1–F12 to media keys. Hold Fn or enable F-keys-as-standard-keys in System Settings → Keyboard.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 340)
    }

    private var bindingForPicker: Binding<HotkeyBinding?> {
        Binding(
            get: { viewModel.binding },
            set: { viewModel.setBinding($0) }
        )
    }

    private var actionBinding: Binding<HotkeyAction> {
        Binding(
            get: { viewModel.action },
            set: { viewModel.setAction($0) }
        )
    }
}
```

(The computed-`Binding` helper pattern matches the existing F-key picker; the section header drops the plural; the F-key picker is relabeled from "Area to Clipboard" — which would become false — to "Hotkey".)

- [ ] **Step 2: Wire the new view model in ScreenshotButtonApp.swift**

Add a stored property next to the others:

```swift
    @State private var saveFolder = SaveFolderViewModel()
```

and update the Settings scene at the bottom of `body`:

```swift
        Settings {
            SettingsView(viewModel: hotkeySettings, saveFolderViewModel: saveFolder)
        }
```

- [ ] **Step 3: Run all tests (compile check + no regressions)**

Expected: PASS — all tests, 0 failures.

- [ ] **Step 4: Commit**

```bash
git add ScreenshotButton/Views/SettingsView.swift ScreenshotButton/ScreenshotButtonApp.swift
git commit -m "feat: add action picker and save folder to Settings"
```

---

### Task 13: UI verification (no commit unless fixes are needed)

Visual changes must be verified per project workflow (`xcodebuildmcp screenshot` / `describe-ui`).

- [ ] **Step 1: Build and run**

Run: `xcodebuildmcp macos build-and-run --project-path ScreenshotButton.xcodeproj --scheme ScreenshotButton`

- [ ] **Step 2: Verify the menu**

Open the menu-bar item and screenshot it (`xcodebuildmcp screenshot`). Confirm six capture items in three groups: Window/Area to Preview, Window/Area to Clipboard, Window/Area to Folder.

- [ ] **Step 3: Verify Settings**

Open Settings… from the menu. Screenshot and `describe-ui`. Confirm: section "Capture Hotkey" with "Hotkey" and "Action" pickers (Action defaults to "Area to Clipboard"), section "Saving" with "Save Folder: Pictures" and a "Choose…" button, and the F-key tip below. Confirm the Action picker lists all six actions.

- [ ] **Step 4: Functional spot-checks**

1. Menu → "Area to Folder", drag a small rectangle: a PNG appears in `~/Pictures` named `ScreenshotButton-<timestamp>.png`, a notification "Screenshot saved to Pictures" appears, Preview does NOT open.
2. Settings → change Action to "Window to Preview", press the configured hotkey (set one if none): the window-picking overlay appears and the capture opens in Preview.
3. Settings → Choose… → pick another folder, repeat (1): the file lands in the newly chosen folder and the notification names it.

If any check fails: use superpowers:systematic-debugging — find the root cause before editing. Fix, re-run the full test suite, commit the fix with a `fix:` message, and re-verify.

---

### Task 14: Documentation

**Files:**
- Modify: `CHANGELOG.md`
- Modify: `TODO.md`
- Modify: `README.md`
- Modify: `docs/ARCHITECTURE.md`

- [ ] **Step 1: CHANGELOG.md — fill the `[Unreleased]` section**

Under `## [Unreleased]` → `### Added`:

```markdown
- **"… to Folder" capture options.** "Window to Folder" and "Area to Folder" save a timestamped PNG (`ScreenshotButton-yyyy-MM-dd-HH-mm-ss.png`) straight into a configurable folder — no Preview, no save dialog. A notification ("Screenshot saved to <folder>") confirms each save; failures surface as the existing "Capture failed" notification.
- **Save folder setting.** Settings → Saving shows the current save folder with a Choose… button (standard folder picker). Defaults to the user's Pictures folder.
- **Selectable hotkey action.** Settings → Capture Hotkey gains an "Action" picker: the global hotkey can now trigger any of the six capture actions. Defaults to "Area to Clipboard" (the previous hardcoded behavior), so existing setups are unchanged.
```

Under `### Changed`:

```markdown
- Menu items "Window to File" / "Area to File" renamed to "Window to Preview" / "Area to Preview" — they have always opened the capture in Preview, and the new "… to Folder" options are the ones that write a file you keep.
- The Settings hotkey picker is now labeled "Hotkey" (was "Area to Clipboard", which stopped being accurate once the action became selectable), and the section header is "Capture Hotkey".
```

- [ ] **Step 2: TODO.md — record the deferred nicety**

Add under the appropriate section (create a `## Deferred` section if none fits):

```markdown
- Clicking the "Screenshot saved to <folder>" notification should reveal the file in Finder (deferred from the 2026-06-12 hotkey-action/folder-sink design — requires a notification category with a reveal action and a UNUserNotificationCenter delegate route).
```

- [ ] **Step 3: README.md — update the "Use" section**

Replace:

```markdown
2. Choose **Window to File / Clipboard** or **Area to File / Clipboard**.
```

with:

```markdown
2. Choose a capture action: **Window/Area to Preview**, **Window/Area to Clipboard**, or **Window/Area to Folder**.
```

and replace:

```markdown
File captures open in Preview. Clipboard captures are pasted into any app that accepts images.
```

with:

```markdown
Preview captures open in the Preview app. Clipboard captures paste into any app that accepts images. Folder captures save a timestamped PNG into your chosen folder (Settings → Saving; defaults to Pictures) and confirm with a notification.
```

- [ ] **Step 4: docs/ARCHITECTURE.md — module layout and data flow**

In the module layout block: add `HotkeyAction, ScreenshotFilename` to the `Core/` line; add `FolderSink, SaveFolderStore, HotkeyActionStore, FolderPicking` to the `Services/` line; add `SaveFolderViewModel` to the `ViewModels/` line; add `FakeFolderPicker` to the `Fakes/` line.

In the data-flow diagram: rename `.toFile` to `.toPreview`, and add under `Sink:`:

```
                 .toFolder      → PNGEncoder → FileWriter (SaveFolderStore folder) → Notifier
```

and change the hotkey flow line `→  OverlayManager.begin(mode: .area, sink: .toClipboard)` to:

```
            →  HotkeyActionStore.load() → OverlayManager.begin(mode:sink:)
```

- [ ] **Step 5: Commit**

```bash
git add CHANGELOG.md TODO.md README.md docs/ARCHITECTURE.md
git commit -m "docs: changelog, TODO, README, architecture for folder sink"
```

---

## Self-review checklist (run after writing, before execution)

- Spec coverage: rename (T1), filename helper (T2), SaveFolderStore (T3), FolderSink + notification copy (T4), `.toFolder` routing + live(notifier:) (T5), HotkeyAction (T6), HotkeyActionStore (T7), VM action (T8), fire-time read (T9), menu pair (T10), picker service + VM (T11), Settings UI + copy decisions (T12), UI verification (T13), docs incl. README gap (T14). TODO deferral covered (T14).
- Types referenced before definition: none — tasks are dependency-ordered (T5 needs T3+T4; T6 needs T5's `.toFolder`; T8 needs T6+T7; T12 needs T8+T11).
- Names consistent: `SaveFolderStore.load(from:)/save(_:to:)/defaultFolder()`, `HotkeyActionStore.load(from:)/save(_:to:)`, `HotkeyAction.defaultAction/.all/.label`, `FolderSink.deliver(_:)` (non-async), `SaveFolderViewModel.folder/folderDisplayName/choose()`, `HotkeySettingsViewModel.action/setAction(_:)`.
