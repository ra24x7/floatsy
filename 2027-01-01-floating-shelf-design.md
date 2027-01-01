# Floating Shelf: Design

Status: approved and built. The app is named Floatsy; "Floating Shelf" was the working name, and remains in the app ID and data folder.

Items marked **(my call)** were chosen by Claude, not requested. Change any of them.

## Why

Filling in forms means typing the same name, dates and numbers again and again. Moving a file or image means keeping two windows open to copy from one and paste into the other. One floating window should end both.

## Goals

- Text typed into form fields, and text copied anywhere, collects in one list that is easy to copy from.
- Files and images dropped or pasted in stay there and can be dragged out to any app.
- The window floats above other apps and can be shown or hidden at any time.
- Files stay until the user removes them.

## Non-goals

- Windows or phone versions, syncing, accounts, or sharing.
- Filling in forms automatically.
- Recording individual keystrokes.

## It has failed if

- It saves text from a password box.
- Anything it stores leaves the Mac.
- Using or removing a shelf item changes or deletes the original file.
- It takes keyboard focus while the user is typing elsewhere.

## The window

```
┌─ Floating shelf ──────── ⏸  📌  ✕ ┐
│  [ Text ]  [ Files ]     🔍 search │
├────────────────────────────────────┤
│  ★ Your name                       │
│  ★ 98xxxxxx10                      │
│    14/03/2027                      │
└────────────────────────────────────┘
```

- ⏸ pauses all automatic saving. 📌 switches floating above other apps on or off. ✕ hides the window; the app keeps running.
- A menu bar icon offers Show/Hide, Pause, Settings and Quit. There is no Dock icon. **(my call)**
- Control+Option+H shows or hides the window, and can be changed in Settings.
- The arrow in the header, a double-click on the header, or dragging the bottom edge up collapses the window to its header. The arrow or a tab opens it again.
- The window can be moved and resized, remembers its position, and appears on every desktop and over full-screen apps. **(my call)**
- Settings holds the shortcut, blocked apps, and open at login (off by default). **(my call)**

## Text

**Typed entries**
- Saved when the user leaves a field or submits the form, and only if they changed its contents. Prefilled text is not saved.
- Only single-line entries of 2 to 100 characters are saved. **(my call)**

**Copied text**
- Any copied text up to 10,000 characters is saved. Longer text is ignored. **(my call)**

**Never saved automatically**
- Password boxes, and anything typed while macOS secure input is on.
- Copies that password managers mark as private or temporary.
- Numbers that pass the standard payment card check. **(my call)**
- Fields labelled as a one-time code, verification code, CVV or password. **(my call)**
- Typed entries in browser address bars and search boxes. **(my call)**
- Anything from a blocked app. Password managers and terminal apps are blocked by default. **(my call)**

**Using the list**
- Click an entry to copy it, or drag it into a field. Each entry can be pinned, edited or deleted.
- Pinned entries come first, in the order they were pinned, then the rest by most recently saved or used.
- Saving the same text again moves the existing entry up and does not create a duplicate.
- Entries stay until removed, like files. "Clear unpinned" removes the rest after a confirmation. **(my call)**

## Files

- Add by dragging in or pressing Cmd+V in the window. This covers files, folders, screenshots and images copied from websites. Pasted images with no filename are saved as PNG with the date and time as the name.
- Copying a file or image elsewhere does not add it. Only dropping or pasting does. **(my call)**
- The shelf keeps its own copy. On the same disk, macOS can make this copy without using much extra space.
- Dragging out always copies and never moves, so the item stays on the shelf.
- Each item shows a thumbnail, name and size. It can also be copied, opened, or removed. Several can be selected and dragged together.
- Removing an item moves the shelf's copy to the Trash. The original is untouched. **(my call)**
- Two files with the same name are both kept.

## Privacy and storage

- Everything is in `~/Library/Application Support/FloatingShelf/`, readable only by the user's Mac account.
- The app makes no network connections.
- The app does not encrypt the list itself. FileVault, if it is on, protects it while the Mac is shut down. **(my call)**

## Permissions

- **Accessibility** is needed to save typed entries. Without it, files and copied text still work, and the window shows how to turn it on.
- macOS may also ask about clipboard access. If refused, typed entries and dragged files still work.

## Known limits

- Some apps and websites do not share field contents with macOS, so some typed entries will be missed. Copying the text is the fallback.
- Password boxes that an app or site does not mark as such cannot be recognised reliably.
- ID numbers such as passport numbers are not recognised, so they will be saved if typed.
- Private browsing windows cannot be detected reliably. Use Pause.
- Some websites only accept files through a "Choose file" button. Dragging onto the file picker it opens should work.

## When something goes wrong

- A file that cannot be copied in shows a short message naming the file, and nothing is half-added.
- If the saved list cannot be read, the app keeps the damaged file as a backup, starts a new list and says so.

## Approaches considered

1. **Native Mac app (chosen).** Light, with direct access to field reading, floating windows and file dragging. Mac only.
2. **Electron app.** Easier to bring to Windows, but heavy for something always open, and it still needs native code to read fields.
3. **Existing apps.** Available immediately, but split across two tools, and typed text is not saved.

The user chose the native app because the two hardest parts depend on macOS features and it is the lightest to leave running.

## Constraints

- macOS 26 on Apple silicon, built with the installed Swift 6.1 command line tools. Full Xcode is not installed and should not be needed.
- No third-party libraries unless one clearly saves work.
- Signed with the certificate already on this Mac, so that the Accessibility permission should survive updates.
- For this Mac only, not the App Store.

## Left to the builder

Visual styling, file layout, storage format and test tooling. The rules for what gets saved must be separate from macOS-specific code so they can be tested automatically.

Two risks to test first, before building the rest:
1. Reading typed entries in Chrome, Safari and a native app, including a form that disappears on submit.
2. Dragging a file out to Finder, a browser upload area and a chat app.

## Done when

- A name typed into a web form in Safari and in Chrome appears in the list, and clicking it copies it.
- Text typed into a password box in both browsers does not appear.
- An image pasted in can be dragged into Finder and into a browser upload area, and remains on the shelf.
- After the original file is deleted, the shelf's copy still opens.
- Text, pins and files are still there after restarting the app.
- Showing the window does not interrupt typing in another app.
