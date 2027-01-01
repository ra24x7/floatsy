import AppKit
import ShelfCore
import SwiftUI

struct FilesTab: View {
    private static let minimumCellWidth: CGFloat = 92

    let model: ShelfModel
    let actions: ShelfActions
    @State private var selection: Set<UUID> = []

    var body: some View {
        VStack(spacing: 0) {
            if model.files.isEmpty { emptyShelf } else { grid }
            if model.copiesInProgress > 0 {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Adding…").foregroundStyle(.secondary)
                }
                .padding(8)
            }
        }
    }

    private var emptyShelf: some View {
        Text("Drop files or images here, or click and press ⌘V.")
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(.rect)
            .onTapGesture(perform: actions.takeKeyboard)
    }

    private var grid: some View {
        GeometryReader { area in
            let columns = max(1, Int(area.size.width / Self.minimumCellWidth))
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(spacing: 4), count: columns), spacing: 12) {
                    ForEach(model.files) { item in
                        FileCell(
                            item: item, isSelected: selection.contains(item.id), dragURLs: { dragURLs(from: item) },
                            select: { select(item, extending: $0) }, copy: { actions.copyFile(item.url) },
                            remove: { remove(item) }
                        )
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 12)
                .frame(minHeight: area.size.height, alignment: .top)
                .background {
                    Color.clear.contentShape(.rect).onTapGesture {
                        selection = []
                        actions.takeKeyboard()
                    }
                }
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

struct FileCell: View {
    private static let thumbnailSize: CGFloat = 76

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
        VStack(spacing: 6) {
            picture
            label
        }
        .padding(6)
        .frame(maxWidth: .infinity)
        .background(isSelected ? AnyShapeStyle(.tint.opacity(0.25)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8))
        .overlay { FileDragArea(urls: dragURLs, select: select, open: open) }
        .overlay(alignment: .top) { if isHovered { controls } }
        .onHover { isHovered = $0 }
        .help(item.url.lastPathComponent)
        .accessibilityElement(children: .contain)
        .task(id: item.id) {
            thumbnail = await FilePreview.thumbnail(for: item.url, side: Self.thumbnailSize)
            size = await FilePreview.size(of: item.url)
        }
    }

    private var picture: some View {
        Image(nsImage: thumbnail ?? NSWorkspace.shared.icon(forFile: item.url.path))
            .resizable()
            .scaledToFit()
            .clipShape(.rect(cornerRadius: 4))
            .frame(maxWidth: .infinity)
            .frame(height: Self.thumbnailSize, alignment: .bottom)
    }

    private var label: some View {
        VStack(spacing: 1) {
            Text(item.url.lastPathComponent)
                .lineLimit(2)
                .truncationMode(.middle)
                .multilineTextAlignment(.center)
            Text(size ?? " ").foregroundStyle(.secondary)
        }
        .font(.caption)
    }

    private var controls: some View {
        HStack(spacing: 2) {
            IconButton("Copy", symbol: "doc.on.doc", tint: .primary, action: copy)
            IconButton("Open", symbol: "arrow.up.forward.square", tint: .primary, action: open)
            IconButton("Remove", symbol: "trash", tint: .primary, action: remove)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background(.regularMaterial, in: .rect(cornerRadius: 6))
    }

    private func open() { NSWorkspace.shared.open(item.url) }
}
