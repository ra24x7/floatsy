import AppKit

final class DropView: NSView {
    private let model: ShelfModel
    private let content: NSView
    private let promiseQueue = OperationQueue()

    init(model: ShelfModel, content: NSView) {
        self.model = model
        self.content = content
        super.init(frame: .zero)
        clipsToBounds = true
        fillWithContent()
        addSubview(content)
        registerForDraggedTypes(
            [.fileURL, .png, .tiff] + NSFilePromiseReceiver.readableDraggedTypes.map { NSPasteboard.PasteboardType($0) }
        )
    }

    required init?(coder: NSCoder) { nil }

    func fillWithContent() {
        content.frame = bounds
        content.autoresizingMask = [.width, .height]
    }

    // Fixed to the top edge, the content is uncovered or covered without moving while the window animates.
    func holdContent(atHeight height: CGFloat) {
        content.frame = NSRect(x: 0, y: bounds.height - height, width: bounds.width, height: height)
        content.autoresizingMask = [.width, .minYMargin]
        content.layoutSubtreeIfNeeded()
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        guard sender.draggingSource == nil else { return [] }
        model.isDropTarget = true
        return .copy
    }

    override func draggingExited(_ sender: (any NSDraggingInfo)?) { model.isDropTarget = false }
    override func draggingEnded(_ sender: any NSDraggingInfo) { model.isDropTarget = false }

    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let pasteboard = sender.draggingPasteboard
        return addFiles(from: pasteboard) || addPromisedFiles(from: pasteboard) || addImage(from: pasteboard)
    }

    func paste(from pasteboard: NSPasteboard) -> Bool {
        if addFiles(from: pasteboard) { return true }
        let isEditingText = window?.firstResponder is NSText
        if isEditingText, pasteboard.string(forType: .string) != nil { return false }
        return addImage(from: pasteboard)
    }

    private func addFiles(from pasteboard: NSPasteboard) -> Bool {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        guard let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL], !urls.isEmpty
        else { return false }
        model.addFiles(urls)
        return true
    }

    private func addPromisedFiles(from pasteboard: NSPasteboard) -> Bool {
        let receivers = pasteboard.readObjects(forClasses: [NSFilePromiseReceiver.self]) as? [NSFilePromiseReceiver]
        guard let receivers, !receivers.isEmpty else { return false }
        for receiver in receivers {
            let folder = FileManager.default.temporaryDirectory.appending(path: "shelf-drop-\(UUID().uuidString)")
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            } catch {
                model.message = "The dropped file could not be received: \(error.localizedDescription)"
                continue
            }
            receive(receiver, in: folder)
        }
        return true
    }

    private func receive(_ receiver: NSFilePromiseReceiver, in folder: URL) {
        let model = model
        receiver.receivePromisedFiles(atDestination: folder, options: [:], operationQueue: promiseQueue) {
            @Sendable url, error in
            let failure = error?.localizedDescription
            Task { @MainActor in
                if let failure {
                    model.message = "“\(url.lastPathComponent)” could not be added: \(failure)"
                } else {
                    model.addFiles([url], temporaryFile: url)
                }
            }
        }
    }

    private func addImage(from pasteboard: NSPasteboard) -> Bool {
        let converted = pasteboard.data(forType: .tiff).flatMap(NSBitmapImageRep.init(data:))?
            .representation(using: .png, properties: [:])
        guard let png = pasteboard.data(forType: .png) ?? converted else { return false }
        model.addImage(png)
        return true
    }
}
