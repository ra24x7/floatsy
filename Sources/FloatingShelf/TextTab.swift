import AppKit
import ShelfCore
import SwiftUI

struct TextTab: View {
    private static let copiedFeedback = Duration.seconds(1)

    let model: ShelfModel
    let actions: ShelfActions
    @State private var query = ""
    @State private var copiedID: UUID?
    @State private var editingID: UUID?
    @State private var isConfirmingClear = false

    private var unpinnedCount: Int { model.texts.ordered.count { !$0.isPinned } }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Search", text: $query).textFieldStyle(.roundedBorder).padding([.horizontal, .bottom], 10)
            if !model.canReadFields { permissionNotice }
            entries
            if unpinnedCount > 0 { clearBar }
        }
    }

    @ViewBuilder private var entries: some View {
        let matches = model.texts.matching(query)
        if matches.isEmpty {
            ContentUnavailableView(
                query.isEmpty ? "No text yet" : "No matches", systemImage: "text.cursor",
                description: Text(query.isEmpty ? "Text you copy or type into forms appears here." : "Try another word.")
            )
        } else {
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(matches) { entry in
                        TextRow(
                            entry: entry, isCopied: copiedID == entry.id, isEditing: editingID == entry.id,
                            perform: { perform($0, on: entry) }
                        )
                    }
                }
                .padding(.horizontal, 6)
            }
        }
    }

    private var permissionNotice: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("To save what you type into forms, turn on Floating Shelf under Accessibility.")
                .font(.callout).fixedSize(horizontal: false, vertical: true)
            Button("Open System Settings", action: openAccessibilitySettings)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.tint.opacity(0.1))
    }

    private var clearBar: some View {
        HStack {
            if isConfirmingClear {
                Text("Remove \(unpinnedCount) unpinned?")
                Spacer()
                Button("Keep") { isConfirmingClear = false }
                Button("Remove", role: .destructive) {
                    isConfirmingClear = false
                    model.updateTexts { $0.clearingUnpinned() }
                }
            } else {
                Spacer()
                Button("Clear unpinned") { isConfirmingClear = true }
            }
        }
        .controlSize(.small)
        .padding(8)
    }

    private func perform(_ action: TextRow.Action, on entry: TextEntry) {
        switch action {
        case .copy: copy(entry)
        case .togglePin: model.updateTexts { $0.settingPinned(entry.id, !entry.isPinned) }
        case .startEditing:
            actions.takeKeyboard()
            editingID = entry.id
        case .finishEditing(let text):
            editingID = nil
            if let text { model.updateTexts { $0.editing(entry.id, to: text) } }
        case .remove: model.updateTexts { $0.removing(entry.id) }
        }
    }

    private func copy(_ entry: TextEntry) {
        actions.copyText(entry.text)
        let copiedAt = Date.now
        copiedID = entry.id
        Task {
            try? await Task.sleep(for: Self.copiedFeedback)
            if copiedID == entry.id { copiedID = nil }
            // Moved only now, so a double-click cannot land on the entry that takes its place.
            model.updateTexts { $0.using(entry.id, at: copiedAt) }
        }
    }

    private func openAccessibilitySettings() {
        let address = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
    }
}

struct TextRow: View {
    enum Action {
        case copy, togglePin, startEditing, remove
        case finishEditing(String?)
    }

    let entry: TextEntry
    let isCopied: Bool
    let isEditing: Bool
    let perform: (Action) -> Void
    @State private var draft = ""
    @State private var isHovered = false
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            IconButton(
                entry.isPinned ? "Unpin" : "Pin", symbol: entry.isPinned ? "star.fill" : "star",
                tint: entry.isPinned ? .yellow : .secondary
            ) { perform(.togglePin) }
            if isEditing { editor } else { label }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(isHovered ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 6))
        .onHover { isHovered = $0 }
    }

    private var editor: some View {
        TextField("Text", text: $draft)
            .focused($isFieldFocused)
            .onAppear {
                draft = entry.text
                isFieldFocused = true
            }
            .onSubmit { perform(.finishEditing(draft)) }
            .onExitCommand { perform(.finishEditing(nil)) }
    }

    private var label: some View {
        HStack(spacing: 6) {
            Button { perform(.copy) } label: {
                Text(entry.text).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
            }
            .buttonStyle(.plain)
            .help("Click to copy, or drag into a field")
            .onDrag { NSItemProvider(object: entry.text as NSString) }
            if isCopied {
                Text("Copied").font(.caption).foregroundStyle(.secondary)
            } else if isHovered {
                IconButton("Edit", symbol: "pencil") { perform(.startEditing) }
                IconButton("Delete", symbol: "trash") { perform(.remove) }
            }
        }
    }
}
