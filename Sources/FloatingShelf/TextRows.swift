import ShelfCore
import SwiftUI

enum TextAction {
    case copy, togglePin, startEditing, remove
    case finishEditing(String?)
}

struct TextMenu: View {
    let entry: TextEntry
    let perform: (TextAction) -> Void

    var body: some View {
        Button("Copy") { perform(.copy) }
        Button(entry.isPinned ? "Unpin" : "Pin") { perform(.togglePin) }
        Button("Edit") { perform(.startEditing) }
        Divider()
        Button("Delete", role: .destructive) { perform(.remove) }
    }
}

struct PinnedTag: View {
    let entry: TextEntry
    let isCopied: Bool
    let perform: (TextAction) -> Void
    @State private var isHovered = false

    var body: some View {
        Button { perform(.copy) } label: {
            Text(entry.text)
                .lineLimit(1)
                .opacity(isCopied ? 0 : 1)
                .overlay { if isCopied { Image(systemName: "checkmark").accessibilityLabel("Copied") } }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(isHovered ? .tertiary : .quaternary, in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help("Click to copy, drag into a field, or right-click for more")
        .onDrag { NSItemProvider(object: entry.text as NSString) }
        .contextMenu { TextMenu(entry: entry, perform: perform) }
        .onHover { isHovered = $0 }
    }
}

struct RecentRow: View {
    let entry: TextEntry
    let isCopied: Bool
    let perform: (TextAction) -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 4) {
            Button { perform(.copy) } label: {
                Text(entry.text)
                    .lineLimit(2)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Click to copy, or drag into a field")
            .onDrag { NSItemProvider(object: entry.text as NSString) }
            if isCopied {
                Text("Copied").font(.callout).foregroundStyle(.secondary)
            } else if isHovered {
                IconButton("Pin", symbol: "star") { perform(.togglePin) }
                IconButton("Edit", symbol: "pencil") { perform(.startEditing) }
                IconButton("Delete", symbol: "trash") { perform(.remove) }
            }
        }
        .padding(.horizontal, 8)
        .background(isHovered ? AnyShapeStyle(.quinary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 6))
        .contextMenu { TextMenu(entry: entry, perform: perform) }
        .onHover { isHovered = $0 }
    }
}

struct TextEditorRow: View {
    let entry: TextEntry
    let perform: (TextAction) -> Void
    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            TextField("Text", text: $draft)
                .textFieldStyle(.plain)
                .focused($isFocused)
                .onSubmit { perform(.finishEditing(draft)) }
                .onExitCommand { perform(.finishEditing(nil)) }
            Button("Save") { perform(.finishEditing(draft)) }.buttonStyle(.plain).foregroundStyle(.tint)
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(.quaternary, in: .rect(cornerRadius: 6))
        .onAppear {
            draft = entry.text
            isFocused = true
        }
    }
}
