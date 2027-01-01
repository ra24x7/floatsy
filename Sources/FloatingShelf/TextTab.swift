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

    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    private var matches: [TextEntry] { model.texts.matching(query) }

    var body: some View {
        VStack(spacing: 0) {
            if !model.texts.ordered.isEmpty { searchField }
            if !model.canReadFields { permissionNotice }
            if matches.isEmpty { emptyShelf } else { entries }
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search", text: $query).textFieldStyle(.plain)
            if !query.isEmpty { IconButton("Clear search", symbol: "xmark.circle.fill") { query = "" } }
        }
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(.quinary, in: .rect(cornerRadius: 7))
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    private var entries: some View {
        let pinned = matches.filter(\.isPinned)
        let recent = matches.filter { !$0.isPinned }
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let editing = pinned.first(where: { $0.id == editingID }) { editor(for: editing).padding(12) }
                if !pinned.isEmpty { pinnedTags(pinned) }
                if !recent.isEmpty { recentList(recent) }
            }
            .animation(reducesMotion ? nil : .snappy, value: matches.map(\.id))
        }
    }

    private func pinnedTags(_ pinned: [TextEntry]) -> some View {
        FlowLayout(spacing: 6) {
            ForEach(pinned) { entry in
                PinnedTag(entry: entry, isCopied: copiedID == entry.id) { perform($0, on: entry) }
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }

    private func recentList(_ recent: [TextEntry]) -> some View {
        LazyVStack(spacing: 1) {
            ForEach(recent) { entry in
                if editingID == entry.id {
                    editor(for: entry)
                } else {
                    RecentRow(entry: entry, isCopied: copiedID == entry.id) { perform($0, on: entry) }
                }
            }
            if query.isEmpty { clearBar }
        }
        .padding(.horizontal, 6)
        .padding(.bottom, 10)
    }

    private func editor(for entry: TextEntry) -> some View {
        TextEditorRow(entry: entry) { perform($0, on: entry) }.id(entry.id)
    }

    private var clearBar: some View {
        HStack(spacing: 12) {
            if isConfirmingClear {
                Text("Delete all unpinned text?")
                Spacer()
                Button("Keep") { isConfirmingClear = false }
                Button("Delete") {
                    isConfirmingClear = false
                    model.updateTexts { $0.clearingUnpinned() }
                }
                .foregroundStyle(.red)
            } else {
                Button("Clear unpinned") { isConfirmingClear = true }
                Spacer()
            }
        }
        .buttonStyle(.plain)
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
        .padding(.top, 10)
    }

    private var emptyShelf: some View {
        Text(query.isEmpty ? "Text you copy or type into forms appears here." : "No text matches “\(query)”.")
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var permissionNotice: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("To save what you type into forms, turn on Floating Shelf under Accessibility.")
                .fixedSize(horizontal: false, vertical: true)
            Button("Open System Settings", action: openAccessibilitySettings)
                .buttonStyle(.plain).fontWeight(.semibold).foregroundStyle(.tint)
        }
        .font(.callout)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(.quinary, in: .rect(cornerRadius: 8))
        .padding([.horizontal, .bottom], 12)
    }

    private func perform(_ action: TextAction, on entry: TextEntry) {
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
