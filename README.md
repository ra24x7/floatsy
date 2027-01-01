<img src="docs/icon.png" width="96" alt="Floatsy icon">

# Floatsy

A small Mac window that floats above your other apps and collects text and files you want to reuse.

- **Text:** anything you copy, and single-line entries you type into forms. Click an entry to copy it, or drag it into a field.
- **Files:** drag files or images in, or click the Files tab and press ⌘V. Drag them out to any app; the shelf keeps its copy.

Everything stays on this Mac. The app makes no network connections.

## Install

There is no ready-made download yet, so you build it yourself. It needs macOS 15 or later and the Xcode command line tools with Swift 6.1 or later (`xcode-select --install`).

```bash
git clone https://github.com/ra24x7/floatsy.git
cd floatsy
scripts/build-app.sh
cp -R build/Floatsy.app /Applications/
open /Applications/Floatsy.app
```

An Apple Development certificate is optional. Without one, macOS asks for the Accessibility permission again each time you rebuild.

`scripts/build-app.sh debug` builds faster while developing. To change the logo, edit `scripts/make-icons.swift` and run `swift scripts/make-icons.swift`.

## Permission

To save what you type into forms, turn on **Floatsy** in System Settings → Privacy & Security → Accessibility. Files and copied text work without it.

## Use

- ⌃⌥H shows or hides the window. Change it in Settings, from the menu bar icon.
- The buttons at the top collapse the window to its header, pause saving, switch floating above other apps, and hide the window. Double-clicking the header also collapses it.
- Password boxes, one-time codes, card numbers, search boxes, and anything from a blocked app are never saved. Pause saving before using a private browsing window, because the app cannot detect one.

## Test

```bash
swift build --build-tests && swift test --skip-build
```

`Tests/manual/form.html` is a page for checking typed entries by hand.

## Uninstall

Turn off "Open at login" in Settings, quit the app and delete it. Its text and files are in `~/Library/Application Support/FloatingShelf/`; delete that folder too if you no longer need them.

## Licence

[MIT](LICENSE). Anyone can use, change and share it.
