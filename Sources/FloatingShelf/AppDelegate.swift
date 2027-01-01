import AppKit
import SwiftUI

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let model = ShelfModel(folder: .applicationSupportDirectory.appending(path: "FloatingShelf"))
    private lazy var clipboard = ClipboardWatcher(model: model)
    private lazy var fields = FieldWatcher(model: model)
    private lazy var hotKey = HotKey { [weak self] in self?.togglePanel() }
    private lazy var panel = makePanel()
    private lazy var settings = makeSettings()
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMainMenu()
        statusItem = makeStatusItem()
        if !hotKey.register(Preferences.shortcut) {
            model.message = "\(Preferences.shortcut.displayName) is used by another app. Choose another in Settings."
        }
        clipboard.start()
        fields.start()
        panel.orderFrontRegardless()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        panel.orderFrontRegardless()
        return false
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.items = [
            item(panel.isVisible ? "Hide Shelf" : "Show Shelf", #selector(togglePanel)),
            item(model.isPaused ? "Resume Saving" : "Pause Saving", #selector(togglePause)),
            .separator(),
            item("Settings…", #selector(showSettings)),
            .separator(),
            NSMenuItem(title: "Quit Floatsy", action: #selector(NSApplication.terminate), keyEquivalent: ""),
        ]
    }

    @objc private func togglePanel() {
        if panel.isVisible { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
    }

    @objc private func togglePause() { model.isPaused.toggle() }

    @objc private func showSettings() {
        NSApp.activate()
        settings.makeKeyAndOrderFront(nil)
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    private func makePanel() -> ShelfPanel {
        let actions = ShelfActions(
            copyText: { [weak self] in
                self?.clipboard.write($0)
                self?.panel.returnKeyboard()
            },
            copyFile: { [weak self] in
                self?.clipboard.write(file: $0)
                self?.panel.returnKeyboard()
            },
            takeKeyboard: { [weak self] in self?.panel.makeKey() },
            hide: { [weak self] in self?.panel.orderOut(nil) },
            setFloating: { [weak self] in
                Preferences.isFloating = $0
                self?.panel.setFloating($0)
            },
            setCollapsed: { [weak self] in self?.panel.setCollapsed($0) }
        )
        let content = DropView(model: model, content: ShelfHostingView(rootView: ShelfView(model: model, actions: actions)))
        return ShelfPanel(
            content: content, isFloating: Preferences.isFloating,
            onCollapse: { [model] in if model.isCollapsed != $0 { model.isCollapsed = $0 } },
            onPaste: { [weak content] in content?.paste(from: $0) ?? false }
        )
    }

    private func makeSettings() -> NSWindow {
        let view = SettingsView(model: model, setShortcut: { [weak self] shortcut in
            guard let self, hotKey.register(shortcut) else { return false }
            Preferences.shortcut = shortcut
            return true
        }, suspendShortcut: { [weak self] isSuspended in
            guard let self else { return }
            if isSuspended { hotKey.unregister() } else { _ = hotKey.register(Preferences.shortcut) }
        })
        let window = NSWindow(contentViewController: NSHostingController(rootView: view))
        window.title = "Floatsy Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    private func makeStatusItem() -> NSStatusItem {
        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let icon = Bundle.main.image(forResource: "MenuIcon")
        icon?.isTemplate = true
        icon?.accessibilityDescription = "Floatsy"
        statusItem.button?.image = icon
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
        return statusItem
    }

    // Never visible, but without it ⌘C, ⌘V and ⌘A do nothing in the app's text fields.
    private func makeMainMenu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
        let editItem = NSMenuItem()
        editItem.submenu = edit
        let menu = NSMenu()
        menu.addItem(NSMenuItem())
        menu.addItem(editItem)
        return menu
    }
}
