import AppKit
import Observation
import ShelfCore

enum ShelfTab: String, CaseIterable {
    case text = "Text"
    case files = "Files"
}

@MainActor @Observable final class ShelfModel {
    private(set) var texts = TextList.empty
    private(set) var files: [FileItem] = []
    private(set) var copiesInProgress = 0
    var message: String?
    var isPaused = false
    var tab = ShelfTab.text
    var canReadFields = false
    var isDropTarget = false
    var isCollapsed = false
    var blockedApps: Set<String> {
        didSet { Preferences.blockedApps = blockedApps }
    }

    private let storage: ShelfStorage
    private let fileStore: FileStore
    private var canSaveTexts = true
    private var rules: CaptureRules { CaptureRules(blockedApps: blockedApps) }

    init(folder: URL) {
        storage = ShelfStorage(folder: folder)
        fileStore = FileStore(folder: folder.appending(path: "Files"))
        blockedApps = Preferences.blockedApps
        loadTexts()
        removeInterruptedCopies()
        reloadFiles()
    }

    func saveTyped(_ session: FieldSession) {
        guard !isPaused,
              let text = rules.typedText(initial: session.initial, final: session.latest, field: session.field)
        else { return }
        updateTexts { $0.saving(text, at: .now) }
    }

    func saveCopied(_ text: String, appIDs: Set<String>, isConcealed: Bool) {
        guard !isPaused, let text = rules.copiedText(text, appIDs: appIDs, isConcealed: isConcealed) else { return }
        updateTexts { $0.saving(text, at: .now) }
    }

    func updateTexts(_ change: (TextList) -> TextList) {
        let updated = change(texts)
        guard updated != texts else { return }
        texts = updated
        guard canSaveTexts else { return }
        do {
            try storage.save(updated)
        } catch {
            message = "Your text list could not be saved: \(error.localizedDescription)"
        }
    }

    func addFiles(_ urls: [URL], temporaryFile: URL? = nil) {
        let store = fileStore
        addInBackground {
            defer { temporaryFile.map(Self.removeTemporaryFile) }
            return urls.compactMap { url in
                Self.failure(adding: url.lastPathComponent) { _ = try store.add(copying: url) }
            }
        }
    }

    func addImage(_ png: Data) {
        let store = fileStore
        addInBackground {
            [Self.failure(adding: "the image") { _ = try store.add(pngData: png, at: .now) }].compactMap(\.self)
        }
    }

    func removeFile(_ item: FileItem) {
        do {
            try fileStore.remove(item)
        } catch {
            message = "“\(item.url.lastPathComponent)” could not be removed: \(error.localizedDescription)"
        }
        reloadFiles()
    }

    private func addInBackground(_ work: @escaping @Sendable () -> [String]) {
        tab = .files
        copiesInProgress += 1
        Task {
            let failures = await Task.detached(operation: work).value
            copiesInProgress -= 1
            reloadFiles()
            if !failures.isEmpty { message = failures.joined(separator: "\n") }
        }
    }

    private nonisolated static func failure(adding name: String, _ work: () throws -> Void) -> String? {
        do {
            try work()
            return nil
        } catch {
            return "“\(name)” could not be added: \(error.localizedDescription)"
        }
    }

    private func loadTexts() {
        do {
            switch try storage.load() {
            case .loaded(let list): texts = list
            case .recovered(let backup):
                message = "The saved text list was damaged, so a new one was started. "
                    + "The old one was kept as \(backup.lastPathComponent)."
            }
        } catch {
            canSaveTexts = false
            message = "The saved text list could not be opened, so new text will not be kept after quitting: "
                + error.localizedDescription
        }
    }

    private nonisolated static func removeTemporaryFile(_ file: URL) {
        try? FileManager.default.removeItem(at: file)
        // rmdir leaves the folder alone if another dropped file is still arriving in it.
        rmdir(file.deletingLastPathComponent().path)
    }

    private func removeInterruptedCopies() {
        do {
            try fileStore.removeInterruptedCopies()
        } catch {
            message = "An unfinished copy could not be cleaned up: \(error.localizedDescription)"
        }
    }

    private func reloadFiles() {
        do {
            files = try fileStore.items()
        } catch {
            message = "The shelf's files could not be listed: \(error.localizedDescription)"
        }
    }
}
