# Floating Shelf Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a floating Mac window that collects reusable text and files, which can be copied or dragged into any app.

**Architecture:** `ShelfCore` is a Swift library holding the saving rules, text list, file store and persistence, with no window code. `FloatingShelf` is the app: an AppKit floating panel showing SwiftUI views, plus watchers for the clipboard and form fields that pass candidates through `ShelfCore`.

**Tech Stack:** Swift 6.1, SwiftUI, AppKit, Accessibility API, Carbon hot keys, Swift Testing. No third-party libraries.

**Spec:** `floating-shelf/docs/2027-01-01-floating-shelf-design.md`

## Global Constraints

- All paths are relative to `/Users/fireball/Desktop/References/floating-shelf/`. Touch nothing outside it except the app's own data folder.
- Target `.macOS(.v15)`: the installed SDK is 15.5, although the Mac runs macOS 26. Command line tools only.
- Data lives in `~/Library/Application Support/FloatingShelf/`: folders `0700`, `list.json` `0600`.
- No network calls. Never log or print captured text.
- Value types return new copies. Files stay under 400 lines and functions under 50. No magic numbers.
- Commits use `<type>: <desc>`, with no AI attribution. Stage named files only.
- Tests use temporary folders, never the real data folder.

**Running tests:** build once, then run the suites at the same time:

```bash
swift build --build-tests && for s in CaptureRules TextList ShelfStorage FileStore; do swift test --skip-build --filter "$s" & done; wait
```

Read every suite's output, since `wait` hides individual failures. If SwiftPM's build lock makes them queue, run one plain `swift test`.

## Review Focus

1. A form disappears on submit before its field can be read: the last value seen is still saved (Task 7).
2. A shelf file is dropped back on the shelf: no duplicate appears (Task 4).
3. Copying in fails partway, such as a full disk or unreadable file: no partial item remains (Task 4).
4. Names with accents, Hindi text or emoji: counted as characters, saved and searched correctly (Tasks 2 and 3).
5. A formatted phone number or date: not mistaken for a payment card (Task 2).

## Files

| Path | Responsibility |
|---|---|
| `Package.swift`, `.gitignore` | Package definition |
| `Sources/ShelfCore/CaptureRules.swift` | Decides what may be saved |
| `Sources/ShelfCore/TextList.swift` | Entries, order, pins, search |
| `Sources/ShelfCore/ShelfStorage.swift` | Loads and saves `list.json` |
| `Sources/ShelfCore/FileStore.swift` | The shelf's file copies |
| `Sources/FloatingShelf/main.swift`, `AppDelegate.swift` | Startup, menu bar icon |
| `Sources/FloatingShelf/ShelfPanel.swift`, `HotKey.swift` | Window and shortcut |
| `Sources/FloatingShelf/ShelfModel.swift` | State shared by the views |
| `Sources/FloatingShelf/ClipboardWatcher.swift`, `FieldWatcher.swift` | Sources of text |
| `Sources/FloatingShelf/TextTab.swift`, `FilesTab.swift`, `SettingsView.swift` | Views |
| `scripts/build-app.sh`, `Resources/Info.plist` | Builds and signs the app |

---

### Task 1: Test the two risks

**Files:** Create `Package.swift`, `.gitignore` (`.build/`, `build/`), `Resources/Info.plist`, `scripts/build-app.sh`, and throwaway code in `Sources/FloatingShelf/main.swift`.

**Produces:** `scripts/build-app.sh`, which writes a signed `build/Floating Shelf.app` with bundle ID `local.floatingshelf` and `LSUIElement` true. It uses the first `Apple Development` identity found by `security find-identity`.

- [ ] Run `git init` in `floating-shelf/`, and commit the two documents.
- [ ] Write the package and build script. Check: `codesign --verify --strict "build/Floating Shelf.app"` exits 0.
- [ ] Throwaway probe A: follow the focused element and report only role, subrole, label and value **length**. For Chromium apps, set `AXManualAccessibility` on the app element.
- [ ] Ask the user to grant Accessibility. Then, with made-up data in a local HTML page, check Safari, Chrome and TextEdit: a name field, a password field, and a form removed on submit.
- [ ] Throwaway probe B: a floating panel with one test image, dragged by its file URL to Finder, a browser upload area and a chat app's message box (do not send).
- [ ] Rebuild, and check that the Accessibility permission still holds.
- [ ] Record the results in `docs/risk-results.md`. **Stop and tell the user if either browser hides its fields, a password field is not marked secure, or dragging fails.**
- [ ] Remove the probe code and commit: `chore: set up package and record risk results`.

### Task 2: Saving rules

**Files:** Create `Sources/ShelfCore/CaptureRules.swift`, `Tests/ShelfCoreTests/CaptureRulesTests.swift`.

**Produces:**
```swift
public struct FieldContext: Sendable, Equatable {
  public let appID: String?; public let label: String
  public let isSecure, isMultiline, isSearchOrAddress: Bool
}
public struct CaptureRules: Sendable {
  public static let defaultBlockedApps: Set<String>
  public init(blockedApps: Set<String>)
  public func typedText(initial: String, final: String, field: FieldContext) -> String?
  public func copiedText(_ text: String, appID: String?, isConcealed: Bool) -> String?
}
```
Both return trimmed text, or `nil` if it must not be saved.

- [ ] Write failing tests in suite `CaptureRules`:
  - Typed: `"Asha Rao"` is saved; unchanged text is not; 1 and 101 characters are not; 2 and 100 are; `"आशा"` and `"José 🎉"` are.
  - Typed: secure, multiline, search/address and blocked-app fields return `nil`.
  - Typed: labels `OTP`, `One-time code`, `Verification code`, `CVV`, `CVC`, `Password`, `Passcode` return `nil` in any letter case; `PIN code` (postal) and `Shotput` are saved.
  - Card numbers `4111 1111 1111 1111` and `4111-1111-1111-1111` return `nil` from both functions.
  - `+91 98765 43210` and `14/03/2027` are saved.
  - Copied: 10,000 characters is saved; 10,001, blank, concealed and blocked-app text is not.
- [ ] Run and confirm they fail, implement, run and confirm they pass. A card is 13 to 19 digits, optionally split by spaces or hyphens, that pass the Luhn check. Labels match on whole words.
- [ ] Default blocked apps: 1Password, Bitwarden, Passwords, Keychain Access, Terminal, iTerm2, Warp, Ghostty. Read each ID from the app if installed, otherwise from the vendor's documentation.
- [ ] Commit: `feat: add rules for what may be saved`.

### Task 3: Text list and storage

**Files:** Create `Sources/ShelfCore/TextList.swift`, `Sources/ShelfCore/ShelfStorage.swift` and matching test files.

**Produces:**
```swift
public struct TextEntry: Codable, Identifiable, Equatable, Sendable {
  public let id: UUID; public let text: String
  public let isPinned: Bool; public let lastUsedAt: Date
}
public struct TextList: Codable, Equatable, Sendable {
  public static let empty: TextList
  public var ordered: [TextEntry] { get }
  public func saving(_ text: String, at: Date) -> TextList
  public func using(_ id: UUID, at: Date) -> TextList
  public func settingPinned(_ id: UUID, _ isPinned: Bool) -> TextList
  public func editing(_ id: UUID, to text: String) -> TextList
  public func removing(_ id: UUID) -> TextList
  public func clearingUnpinned() -> TextList
  public func matching(_ query: String) -> [TextEntry]
}
public struct ShelfStorage: Sendable {
  public enum LoadResult: Equatable { case loaded(TextList), recovered(backup: URL) }
  public init(folder: URL)
  public func load() throws -> LoadResult
  public func save(_ list: TextList) throws
}
```

- [ ] Write failing tests in suite `TextList`: pinned first, then newest; saving the same text keeps one entry, its ID and its pin, and moves it up; editing to match another entry merges them and keeps a pin; editing to blank changes nothing; clearing keeps pins; `"jose"` finds `"José"`; an empty search returns everything.
- [ ] Write failing tests in suite `ShelfStorage`: a list survives save and load; a missing file loads as empty; a damaged file is renamed to a backup with its contents unchanged and returns `.recovered`; a second damaged file does not overwrite the first backup; permissions are `0700` and `0600`.
- [ ] Run and confirm they fail, implement with atomic writes, run and confirm they pass.
- [ ] Commit: `feat: add text list and storage`.

### Task 4: File store

**Files:** Create `Sources/ShelfCore/FileStore.swift`, `Tests/ShelfCoreTests/FileStoreTests.swift`.

**Produces:**
```swift
public struct FileItem: Identifiable, Equatable, Sendable {
  public let id: UUID; public let url: URL; public let addedAt: Date
}
public struct FileStore: Sendable {
  public init(folder: URL)
  public func items() throws -> [FileItem]            // newest first
  public func add(copying source: URL) throws -> FileItem
  public func add(pngData: Data, at: Date) throws -> FileItem
  public func remove(_ item: FileItem) throws         // moves to Trash
}
```
Each item is stored as `<folder>/<UUID>/<original name>`, so names never clash and no index is needed.

- [ ] Write failing tests in suite `FileStore`: a file and a folder copy in; deleting the original leaves the copy readable; two files named `a.txt` both stay; PNG data is named `Image 2027-01-01 at 15.20.00.png`; adding something already inside the store returns the existing item; an unreadable source throws and leaves no folder behind; removing leaves the original alone; a new `FileStore` on the same folder lists the same items.
- [ ] Run and confirm they fail, implement, run and confirm they pass. Copy into a hidden temporary folder and rename it when complete. `FileManager.copyItem` already clones on the same disk.
- [ ] Commit: `feat: add file store`.

### Task 5: Floating window

**Files:** Create `main.swift`, `AppDelegate.swift`, `ShelfPanel.swift`, `HotKey.swift`, `ShelfModel.swift`.

**Consumes:** Tasks 2 to 4.

**Produces:**
```swift
@MainActor @Observable final class ShelfModel {
  private(set) var texts: TextList; private(set) var files: [FileItem]
  private(set) var message: String?; var isPaused: Bool
  func saveTyped(initial: String, final: String, field: FieldContext)
  func saveCopied(_ text: String, appID: String?, isConcealed: Bool)
  func updateTexts(_ change: (TextList) -> TextList)
  func addFiles(_ urls: [URL]); func addImage(_ png: Data); func removeFile(_ item: FileItem)
}
```

- [ ] Panel: a `.nonactivatingPanel` at floating level that joins all Spaces and full-screen apps, can become key for search and Cmd+V, and remembers its frame. Showing it uses `orderFrontRegardless()`, so focus stays in the other app.
- [ ] Header with pause, float on/off, and hide. Menu bar icon with Show/Hide, Pause, Settings and Quit. Control+Option+S through `RegisterEventHotKey`.
- [ ] Model: pausing blocks both save functions but not dropping files. A failed save or damaged list sets `message`, which the window shows.
- [ ] Check by running it: type in TextEdit while toggling the window, and no characters are lost. Check over a full-screen app and on a second desktop. Restart and confirm the position is kept.
- [ ] Commit: `feat: add floating window, menu and shortcut`.

### Task 6: Text tab and copied text

**Files:** Create `ClipboardWatcher.swift`, `TextTab.swift`.

**Consumes:** `ShelfModel.saveCopied`, `updateTexts`.
**Produces:** `ClipboardWatcher.start()`, `.stop()`, and `.write(_ text: String)`, which the watcher does not save again.

- [ ] Watcher: check `changeCount` every 0.5 seconds. Treat `org.nspasteboard.ConcealedType`, `TransientType` and `AutoGeneratedType` as concealed. Ignore copied files.
- [ ] Tab: search, click to copy with brief "Copied" feedback, drag as text, pin, edit, delete, and "Clear unpinned" with a confirmation.
- [ ] Check by running it: copy text in Safari and it appears once; click it and paste into TextEdit; pin it, restart, and it is still pinned; copy text marked concealed by a small test script and it does not appear.
- [ ] Commit: `feat: collect copied text`.

### Task 7: Typed entries

**Files:** Create `FieldWatcher.swift`; modify `AppDelegate.swift`, `TextTab.swift`.

**Consumes:** `ShelfModel.saveTyped`, and the findings in `docs/risk-results.md`.
**Produces:** `FieldWatcher.start()`, `.stop()`, `static var hasPermission: Bool`.

- [ ] On focus, remember the field's initial value and context. On each value change, keep the latest value in memory. When focus moves, the field disappears or the app changes, call `saveTyped` once.
- [ ] If the field is secure or `IsSecureEventInputEnabled()` is true, never read its value, and drop anything held in memory.
- [ ] If sending a form empties the field, use the last non-empty value.
- [ ] Without permission, the Text tab shows a short explanation and an "Open System Settings" button. Saving starts once permission is granted, without a restart.
- [ ] Check with Task 1's local page in Safari and Chrome: a name is saved once; prefilled text is not saved; a password is not saved; the form that disappears still saves its name; nothing is saved while paused.
- [ ] Commit: `feat: collect typed form entries`.

### Task 8: Files tab

**Files:** Create `FilesTab.swift`.

**Consumes:** `ShelfModel.addFiles`, `addImage`, `removeFile`.

- [ ] Accept drops and Cmd+V for files, folders and image data, converting images to PNG. If both a file and image data are offered, use the file.
- [ ] Show a Quick Look thumbnail, name and size. Allow selecting several. Each item can be copied, opened or removed.
- [ ] Drag out through an AppKit drag source that allows only `.copy`, in every context. This is what stops Finder from moving the shelf's copy.
- [ ] Copy files in off the main thread, so a large file does not freeze the window.
- [ ] Check by running it: paste a screenshot, then drag it to Finder and a browser upload area, and it stays on the shelf; drag two files at once; drag a file onto an open file picker; remove an item and find it in the Trash with the original intact.
- [ ] Commit: `feat: add files tab`.

### Task 9: Settings

**Files:** Create `SettingsView.swift`; modify `AppDelegate.swift`, `HotKey.swift`.

- [ ] Add a shortcut recorder, blocked apps (add from an app picker, remove), and open at login through `SMAppService.mainApp`, off by default. A shortcut already in use shows a message and keeps the old one.
- [ ] Check by running it: change the shortcut and restart; block TextEdit and confirm that text copied there is not saved; turn open at login on, then off again.
- [ ] Commit: `feat: add settings`.

### Task 10: Final check

- [ ] Run all four test suites and read every result.
- [ ] Go through each line of "Done when" in the spec, and record the result in `docs/acceptance.md`.
- [ ] Confirm that `lsof -i -a -p <pid>` shows no connections for the running app, and that no source file prints captured text.
- [ ] Write a short `README.md`: how to build, grant permission, use, and uninstall, including the data folder's location.
- [ ] Ask the user before copying the app to `/Applications`.
- [ ] Commit: `docs: add readme and acceptance results`.
