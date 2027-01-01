import Foundation

public struct ShelfStorage: Sendable {
    public enum LoadResult: Equatable {
        case loaded(TextList)
        case recovered(backup: URL)
    }

    private static let ownerOnlyFolder = 0o700
    private static let ownerOnlyFile = 0o600

    private let folder: URL
    private var listFile: URL { folder.appending(path: "list.json") }

    public init(folder: URL) {
        self.folder = folder
    }

    public func load() throws -> LoadResult {
        guard FileManager.default.fileExists(atPath: listFile.path) else { return .loaded(.empty) }
        let data = try Data(contentsOf: listFile)
        do {
            return .loaded(try JSONDecoder().decode(TextList.self, from: data))
        } catch is DecodingError {
            let backup = folder.appending(path: "list-damaged-\(UUID().uuidString).json")
            try FileManager.default.moveItem(at: listFile, to: backup)
            return .recovered(backup: backup)
        }
    }

    public func save(_ list: TextList) throws {
        let files = FileManager.default
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        try files.setAttributes([.posixPermissions: Self.ownerOnlyFolder], ofItemAtPath: folder.path)
        try JSONEncoder().encode(list).write(to: listFile, options: .atomic)
        try files.setAttributes([.posixPermissions: Self.ownerOnlyFile], ofItemAtPath: listFile.path)
    }
}
