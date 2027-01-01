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
            Picker("Show", selection: $model.tab) {
                ForEach(ShelfTab.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(10)
            if let message = model.message { banner(message) }
            switch model.tab {
            case .text: TextTab(model: model, actions: actions)
            case .files: FilesTab(model: model, actions: actions)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(.background)
        .overlay {
            if model.isDropTarget {
                RoundedRectangle(cornerRadius: 8).strokeBorder(.tint, lineWidth: 3).padding(3)
            }
        }
    }

    private func banner(_ message: String) -> some View {
        HStack(alignment: .top) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text(message).font(.callout).frame(maxWidth: .infinity, alignment: .leading)
            IconButton("Dismiss", symbol: "xmark") { model.message = nil }
        }
        .padding(10)
        .background(.orange.opacity(0.12))
    }
}

struct WindowControls: View {
    @Bindable var model: ShelfModel
    let actions: ShelfActions
    @State private var isFloating = Preferences.isFloating

    var body: some View {
        HStack(spacing: 10) {
            IconButton(
                model.isPaused ? "Resume saving" : "Pause saving",
                symbol: model.isPaused ? "play.fill" : "pause.fill", tint: model.isPaused ? .orange : .secondary
            ) { model.isPaused.toggle() }
            IconButton(
                isFloating ? "Stop floating above other apps" : "Float above other apps",
                symbol: isFloating ? "pin.fill" : "pin", tint: isFloating ? .accentColor : .secondary
            ) {
                isFloating.toggle()
                actions.setFloating(isFloating)
            }
            IconButton("Hide", symbol: "xmark", action: actions.hide)
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
    }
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
            Image(systemName: symbol).foregroundStyle(tint).frame(width: 18, height: 18).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
    }
}
