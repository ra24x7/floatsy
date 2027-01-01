import AppKit
import SwiftUI

struct FileDragArea: NSViewRepresentable {
    let urls: () -> [URL]
    let select: (Bool) -> Void
    let open: () -> Void

    func makeNSView(context: Context) -> FileDragView { FileDragView(area: self) }
    func updateNSView(_ view: FileDragView, context: Context) { view.area = self }
}

final class FileDragView: NSView, NSDraggingSource {
    private static let iconSize = NSSize(width: 48, height: 48)
    private static let dragThreshold: CGFloat = 4

    var area: FileDragArea
    private var mouseDownPoint: NSPoint?

    init(area: FileDragArea) {
        self.area = area
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { nil }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        mouseDownPoint = event.locationInWindow
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = mouseDownPoint,
              hypot(event.locationInWindow.x - start.x, event.locationInWindow.y - start.y) > Self.dragThreshold
        else { return }
        mouseDownPoint = nil
        let origin = convert(event.locationInWindow, from: nil)
        let items = area.urls().map { url in
            let item = NSDraggingItem(pasteboardWriter: url as NSURL)
            item.setDraggingFrame(
                NSRect(origin: origin, size: Self.iconSize), contents: NSWorkspace.shared.icon(forFile: url.path)
            )
            return item
        }
        beginDraggingSession(with: items, event: event, source: self)
    }

    override func mouseUp(with event: NSEvent) {
        guard mouseDownPoint != nil else { return }
        mouseDownPoint = nil
        if event.clickCount == 2 { return area.open() }
        area.select(event.modifierFlags.contains(.command))
    }

    // Offering only "copy" stops Finder from moving the shelf's own file away.
    func draggingSession(
        _ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation { .copy }

    func ignoreModifierKeys(for session: NSDraggingSession) -> Bool { true }
}
