import AppKit
import SwiftUI

final class ShelfPanel: NSPanel, NSWindowDelegate {
    static let headerHeight: CGFloat = 42
    private static let defaultSize = NSSize(width: 300, height: 400)
    private static let minimumSize = NSSize(width: 240, height: headerHeight)
    private static let collapseBelow: CGFloat = 130
    private static let screenMargin: CGFloat = 24

    private let dropView: DropView
    private let onPaste: (NSPasteboard) -> Bool
    private let onCollapse: (Bool) -> Void

    override var canBecomeKey: Bool { true }

    init(content: DropView, isFloating: Bool, onCollapse: @escaping (Bool) -> Void,
         onPaste: @escaping (NSPasteboard) -> Bool) {
        dropView = content
        self.onPaste = onPaste
        self.onCollapse = onCollapse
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
        delegate = self
        reportHeight()
    }

    func setFloating(_ isFloating: Bool) {
        level = isFloating ? .floating : .normal
    }

    func setCollapsed(_ isCollapsed: Bool) {
        let expanded = Preferences.expandedHeight.map { CGFloat($0) } ?? Self.defaultSize.height
        let height = isCollapsed ? Self.headerHeight : expanded
        let resized = NSRect(x: frame.minX, y: frame.maxY - height, width: frame.width, height: height)
        let visible = isCollapsed ? resized : constrainFrameRect(resized, to: screen)
        onCollapse(false)
        dropView.holdContent(atHeight: max(frame.height, visible.height))
        setFrame(visible, display: true, animate: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        dropView.fillWithContent()
        // The last resize notification arrives just before the animation reaches its final height.
        reportHeight()
    }

    func windowDidResize(_ notification: Notification) { reportHeight() }

    func windowDidEndLiveResize(_ notification: Notification) {
        if frame.height < Self.collapseBelow {
            setCollapsed(true)
        } else {
            Preferences.expandedHeight = frame.height
        }
    }

    private func reportHeight() { onCollapse(frame.height <= Self.headerHeight) }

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
