import AppKit
import SwiftUI

struct ShelfActions {
    let copyText: (String) -> Void
    let copyFile: (URL) -> Void
    let takeKeyboard: () -> Void
    let hide: () -> Void
    let setFloating: (Bool) -> Void
}

struct ShelfView: View {
    @Bindable var model: ShelfModel
    let actions: ShelfActions

    var body: some View {
        VStack(spacing: 0) {
            ShelfHeader(model: model, actions: actions)
            if model.isPaused { pausedNotice }
            if let message = model.message { banner(message) }
            switch model.tab {
            case .text: TextTab(model: model, actions: actions)
            case .files: FilesTab(model: model, actions: actions)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(nsColor: .windowBackgroundColor))
        .overlay {
            if model.isDropTarget {
                RoundedRectangle(cornerRadius: 10).strokeBorder(.tint, lineWidth: 2).padding(2)
            }
        }
        .ignoresSafeArea()
    }

    private var pausedNotice: some View {
        HStack {
            Text("Paused. New text isn’t being saved.")
            Spacer()
            Button("Resume") { model.isPaused = false }.buttonStyle(.plain).foregroundStyle(.tint)
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    private func banner(_ message: String) -> some View {
        HStack(alignment: .top) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(message).font(.callout).frame(maxWidth: .infinity, alignment: .leading)
            IconButton("Dismiss", symbol: "xmark") { model.message = nil }
        }
        .padding(10)
        .background(.quinary, in: .rect(cornerRadius: 8))
        .padding([.horizontal, .bottom], 10)
    }
}

struct ShelfHeader: View {
    @Bindable var model: ShelfModel
    let actions: ShelfActions
    @State private var isFloating = Preferences.isFloating

    var body: some View {
        HStack(spacing: 14) {
            ForEach(ShelfTab.allCases, id: \.self, content: tabButton)
            WindowDragArea()
            HStack(spacing: 8) {
                IconButton(
                    model.isPaused ? "Resume saving" : "Pause saving",
                    symbol: model.isPaused ? "play.fill" : "pause.fill",
                    tint: model.isPaused ? .accentColor : .secondary
                ) { model.isPaused.toggle() }
                IconButton(
                    isFloating ? "Stop floating above other apps" : "Float above other apps",
                    symbol: isFloating ? "pin.fill" : "pin.slash"
                ) {
                    isFloating.toggle()
                    actions.setFloating(isFloating)
                }
                IconButton("Hide", symbol: "xmark", action: actions.hide)
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 10)
        .frame(height: 42)
    }

    private func tabButton(_ tab: ShelfTab) -> some View {
        let isSelected = model.tab == tab
        return Button(tab.rawValue) { model.tab = tab }
            .buttonStyle(.plain)
            .fontWeight(.semibold)
            .foregroundStyle(isSelected ? .primary : .secondary)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

struct WindowDragArea: NSViewRepresentable {
    final class DragView: NSView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }

    func makeNSView(context: Context) -> DragView { DragView() }
    func updateNSView(_ view: DragView, context: Context) {}
}

struct IconButton: View {
    let title: String
    let symbol: String
    let tint: Color
    let action: () -> Void

    init(_ title: String, symbol: String, tint: Color = .secondary, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.tint = tint
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 12)).foregroundStyle(tint).frame(width: 20, height: 20).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
    }
}
