import Foundation
import Testing
@testable import ShelfCore

@Suite struct ShelfStorageTests {
    let temporary: TemporaryFolder
    let folder: URL
    let storage: ShelfStorage
    var listFile: URL { folder.appending(path: "list.json") }

    init() throws {
        temporary = try TemporaryFolder()
        folder = temporary.url.appending(path: "data")
        storage = ShelfStorage(folder: folder)
    }

    func permissions(_ url: URL) throws -> Int? {
        try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
    }

    func recoverDamaged(_ contents: String) throws -> URL {
        _ = try temporary.file("data/list.json", contents)
        guard case .recovered(let backup) = try storage.load() else {
            throw CocoaError(.fileReadUnknown)
        }
        return backup
    }

    @Test func listSurvivesSaveAndLoad() throws {
        let list = TextList.empty.saving("José 🎉", at: Date()).saving("आशा", at: Date())
        try storage.save(list)
        #expect(list.ordered.count == 2)
        #expect(try storage.load() == .loaded(list))
    }

    @Test func missingFileLoadsAsEmpty() throws {
        #expect(try storage.load() == .loaded(.empty))
    }

    @Test func damagedFileIsKeptAsBackup() throws {
        let backup = try recoverDamaged("not json")
        #expect(try String(contentsOf: backup, encoding: .utf8) == "not json")
        #expect(try storage.load() == .loaded(.empty))
    }

    @Test func secondDamagedFileKeepsFirstBackup() throws {
        let first = try recoverDamaged("first")
        let second = try recoverDamaged("second")
        #expect(try String(contentsOf: first, encoding: .utf8) == "first")
        #expect(try String(contentsOf: second, encoding: .utf8) == "second")
    }

    @Test func onlyOwnerCanRead() throws {
        try storage.save(.empty)
        try storage.save(.empty.saving("again", at: Date()))
        #expect(try permissions(folder) == 0o700)
        #expect(try permissions(listFile) == 0o600)
    }
}
