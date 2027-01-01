import AppKit
import SwiftUI

final class ShelfPanel: NSPanel {
    private static let defaultSize = NSSize(width: 300, height: 400)
    private static let minimumSize = NSSize(width: 250, height: 200)
    private static let screenMargin: CGFloat = 24

    private let onPaste: (NSPasteboard) -> Bool

    override var canBecomeKey: Bool { true }

    init(content: NSView, isFloating: Bool, onPaste: @escaping (NSPasteboard) -> Bool) {
        self.onPaste = onPaste
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.defaultSize),
            styleMask: [.titled, .resizable, .nonactivatingPanel, .fullSizeContentView], backing: .buffered, defer: false
        )
        title = "Floating Shelf"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        contentView = content
        minSize = Self.minimumSize
        hidesOnDeactivate = false
        // Clicking an entry must leave the keyboard with the form being filled in.
        becomesKeyOnlyIfNeeded = true
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            standardWindowButton(button)?.isHidden = true
        }
        setFloating(isFloating)
        restorePosition()
    }

    func setFloating(_ isFloating: Bool) {
        level = isFloating ? .floating : .normal
    }

    func returnKeyboard() {
        guard isKeyWindow else { return }
        orderOut(nil)
        orderFrontRegardless()
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        let key = event.characters(byApplyingModifiers: .command)?.lowercased()
        if flags == .command, key == "v", onPaste(.general) { return true }
        return super.performKeyEquivalent(with: event)
    }

    private func restorePosition() {
        let name = "ShelfPanel"
        if !setFrameUsingName(name), let screen = NSScreen.main?.visibleFrame {
            setFrameTopLeftPoint(NSPoint(
                x: screen.maxX - frame.width - Self.screenMargin, y: screen.maxY - Self.screenMargin
            ))
        }
        setFrameAutosaveName(name)
    }
}

final class ShelfHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
