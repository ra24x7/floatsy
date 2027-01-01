import Foundation

public struct FileItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let url: URL
    public let addedAt: Date
}

public struct FileStore: Sendable {
    private static let finderMetadata = ".DS_Store"
    private static let partialPrefix = ".adding-"

    private let folder: URL
    private let trash: @Sendable (URL) throws -> Void

    public init(folder: URL) {
        self.init(folder: folder) { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
    }

    init(folder: URL, trash: @escaping @Sendable (URL) throws -> Void) {
        self.folder = folder
        self.trash = trash
    }

    public func items() throws -> [FileItem] {
        guard FileManager.default.fileExists(atPath: folder.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .compactMap(UUID.init(uuidString:))
            .compactMap(item)
            .sorted { $0.addedAt > $1.addedAt }
    }

    public func add(copying source: URL) throws -> FileItem {
        if let existing = try existingItem(at: source) { return existing }
        let original = source.resolvingSymlinksInPath()
        guard !isInside(folder, ancestor: original) else {
            throw CocoaError(.fileWriteInvalidFileName, userInfo: [NSFilePathErrorKey: source.path])
        }
        return try add(named: source.lastPathComponent) {
            try FileManager.default.copyItem(at: original, to: $0)
        }
    }

    public func add(pngData: Data, at date: Date) throws -> FileItem {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return try add(named: "Image \(formatter.string(from: date)).png") { try pngData.write(to: $0) }
    }

    public func remove(_ item: FileItem) throws {
        try trash(item.url)
        try FileManager.default.removeItem(at: itemFolder(item.id))
    }

    // Only safe before any copy starts, because a running copy looks the same as an interrupted one.
    public func removeInterruptedCopies() throws {
        let files = FileManager.default
        guard files.fileExists(atPath: folder.path) else { return }
        for name in try files.contentsOfDirectory(atPath: folder.path) where name.hasPrefix(Self.partialPrefix) {
            try files.removeItem(at: folder.appending(path: name))
        }
    }

    private func itemFolder(_ id: UUID) -> URL {
        folder.appending(path: id.uuidString, directoryHint: .isDirectory)
    }

    private func item(_ id: UUID) throws -> FileItem? {
        let files = FileManager.default
        let itemFolder = itemFolder(id)
        let names = try files.contentsOfDirectory(atPath: itemFolder.path)
        guard let name = names.first(where: { $0 != Self.finderMetadata }),
              let addedAt = try files.attributesOfItem(atPath: itemFolder.path)[.creationDate] as? Date
        else { return nil }
        return FileItem(id: id, url: itemFolder.appending(path: name), addedAt: addedAt)
    }

    private func existingItem(at source: URL) throws -> FileItem? {
        let parent = source.deletingLastPathComponent()
        guard let id = UUID(uuidString: parent.lastPathComponent),
              resolvedPath(parent.deletingLastPathComponent()) == resolvedPath(folder) else { return nil }
        return try item(id)
    }

    private func isInside(_ url: URL, ancestor: URL) -> Bool {
        "\(resolvedPath(url))/".hasPrefix("\(resolvedPath(ancestor))/")
    }

    private func resolvedPath(_ url: URL) -> String {
        url.resolvingSymlinksInPath().path
    }

    // Copies into a hidden folder first, so an interrupted copy never appears as an item.
    private func add(named name: String, writing: (URL) throws -> Void) throws -> FileItem {
        let files = FileManager.default
        let id = UUID()
        let partial = folder.appending(path: Self.partialPrefix + id.uuidString, directoryHint: .isDirectory)
        try files.createDirectory(at: partial, withIntermediateDirectories: true)
        do {
            try writing(partial.appending(path: name))
            try files.moveItem(at: partial, to: itemFolder(id))
        } catch {
            try? files.removeItem(at: partial)
            throw error
        }
        guard let item = try item(id) else { throw CocoaError(.fileReadNoSuchFile) }
        return item
    }
}
