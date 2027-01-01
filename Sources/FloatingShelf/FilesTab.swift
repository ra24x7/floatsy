import AppKit
import ShelfCore
import SwiftUI

struct FilesTab: View {
    let model: ShelfModel
    let actions: ShelfActions
    @State private var selection: Set<UUID> = []

    var body: some View {
        VStack(spacing: 0) {
            if model.files.isEmpty {
                ContentUnavailableView(
                    "No files yet", systemImage: "tray.and.arrow.down",
                    description: Text("Drag files or images here, or click here and press ⌘V.")
                )
                .contentShape(.rect)
                .onTapGesture(perform: actions.takeKeyboard)
            } else {
                list
            }
            if model.copiesInProgress > 0 {
                ProgressView("Adding…").controlSize(.small).padding(8)
            }
        }
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 2) {
                ForEach(model.files) { item in
                    FileRow(
                        item: item, isSelected: selection.contains(item.id), dragURLs: { dragURLs(from: item) },
                        select: { select(item, extending: $0) }, copy: { actions.copyFile(item.url) },
                        remove: { remove(item) }
                    )
                }
            }
            .padding(.horizontal, 6)
        }
        .background {
            Color.clear.contentShape(.rect).onTapGesture {
                selection = []
                actions.takeKeyboard()
            }
        }
    }

    private func dragURLs(from item: FileItem) -> [URL] {
        guard selection.contains(item.id) else { return [item.url] }
        return model.files.filter { selection.contains($0.id) }.map(\.url)
    }

    private func select(_ item: FileItem, extending: Bool) {
        actions.takeKeyboard()
        selection = extending ? selection.symmetricDifference([item.id]) : [item.id]
    }

    private func remove(_ item: FileItem) {
        selection = selection.subtracting([item.id])
        model.removeFile(item)
    }
}

struct FileRow: View {
    private static let thumbnailSize: CGFloat = 40

    let item: FileItem
    let isSelected: Bool
    let dragURLs: () -> [URL]
    let select: (Bool) -> Void
    let copy: () -> Void
    let remove: () -> Void
    @State private var thumbnail: NSImage?
    @State private var size: String?
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 6) {
            summary.overlay {
                FileDragArea(urls: dragURLs, select: select, open: open)
            }
            if isHovered {
                IconButton("Copy", symbol: "doc.on.doc", action: copy)
                IconButton("Open", symbol: "arrow.up.forward.square", action: open)
                IconButton("Remove", symbol: "trash", action: remove)
            }
        }
        .padding(6)
        .background(background, in: .rect(cornerRadius: 6))
        .onHover { isHovered = $0 }
        .task(id: item.id) {
            thumbnail = await FilePreview.thumbnail(for: item.url, side: Self.thumbnailSize)
            size = await FilePreview.size(of: item.url)
        }
    }

    private var background: AnyShapeStyle {
        if isSelected { return AnyShapeStyle(.tint.opacity(0.25)) }
        return isHovered ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear)
    }

    private var summary: some View {
        HStack(spacing: 10) {
            Image(nsImage: thumbnail ?? NSWorkspace.shared.icon(forFile: item.url.path))
                .resizable().scaledToFit().frame(width: Self.thumbnailSize, height: Self.thumbnailSize)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.url.lastPathComponent).lineLimit(1).truncationMode(.middle)
                Text(size ?? " ").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }

    private func open() { NSWorkspace.shared.open(item.url) }
}
