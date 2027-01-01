import Foundation
import Testing
@testable import ShelfCore

@Suite struct FileStoreTests {
    let temporary: TemporaryFolder
    let folder: URL
    let trashFolder: URL
    let store: FileStore

    init() throws {
        temporary = try TemporaryFolder()
        folder = temporary.url.appending(path: "store")
        let trash = temporary.url.appending(path: "trash")
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        trashFolder = trash
        store = FileStore(folder: folder) {
            try FileManager.default.moveItem(at: $0, to: trash.appending(path: $0.lastPathComponent))
        }
    }

    func contents(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    @Test func copyOutlivesOriginal() throws {
        let source = try temporary.file("a.txt")
        let item = try store.add(copying: source)
        try FileManager.default.removeItem(at: source)
        #expect(item.url.lastPathComponent == "a.txt")
        #expect(try contents(item.url) == "hello")
    }

    @Test func copiesFolders() throws {
        let inner = try temporary.file("Trip/day1/note.txt")
        let item = try store.add(copying: inner.deletingLastPathComponent().deletingLastPathComponent())
        #expect(try contents(item.url.appending(path: "day1/note.txt")) == "hello")
    }

    @Test func copiesTargetOfSymbolicLink() throws {
        let target = try temporary.file("real.txt")
        let link = temporary.url.appending(path: "link.txt")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        let item = try store.add(copying: link)
        try FileManager.default.removeItem(at: target)
        #expect(item.url.lastPathComponent == "link.txt")
        #expect(try contents(item.url) == "hello")
    }

    @Test func keepsBothFilesWithSameName() throws {
        _ = try store.add(copying: try temporary.file("one/a.txt", "1"))
        _ = try store.add(copying: try temporary.file("two/a.txt", "2"))
        #expect(try store.items().map { try contents($0.url) } == ["2", "1"])
    }

    @Test func namesPNGByDateAndTime() throws {
        let parts = DateComponents(year: 2027, month: 1, day: 1, hour: 15, minute: 20, second: 0)
        let date = try #require(Calendar(identifier: .gregorian).date(from: parts))
        let item = try store.add(pngData: Data("png".utf8), at: date)
        #expect(item.url.lastPathComponent == "Image 2027-01-01 at 15.20.00.png")
        #expect(try contents(item.url) == "png")
    }

    @Test func addingItemAlreadyOnShelfReturnsIt() throws {
        let item = try store.add(copying: try temporary.file("a.txt"))
        #expect(try store.add(copying: item.url) == item)
        #expect(try store.items() == [item])
    }

    @Test func failedCopyLeavesNothingBehind() throws {
        let source = try temporary.file("locked.txt")
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: source.path)
        #expect(throws: CocoaError.self) { try store.add(copying: source) }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [])
    }

    @Test func refusesFolderThatContainsTheStore() throws {
        #expect(throws: CocoaError.self) { try store.add(copying: temporary.url) }
        #expect(try store.items() == [])
    }

    @Test func removingMovesCopyToTrashAndKeepsOriginal() throws {
        let source = try temporary.file("a.txt")
        try store.remove(try store.add(copying: source))
        #expect(try store.items() == [])
        #expect(try contents(source) == "hello")
        #expect(try contents(trashFolder.appending(path: "a.txt")) == "hello")
    }

    @Test func newStoreListsSameItems() throws {
        let item = try store.add(copying: try temporary.file("a.txt"))
        #expect(try FileStore(folder: folder).items() == [item])
    }

    @Test func removesOnlyInterruptedCopies() throws {
        let item = try store.add(copying: try temporary.file("a.txt"))
        _ = try temporary.file("store/.adding-\(UUID().uuidString)/half.mov")
        try store.removeInterruptedCopies()
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path) == [item.id.uuidString])
        #expect(try contents(item.url) == "hello")
    }

    @Test func removingInterruptedCopiesFromMissingStoreDoesNothing() throws {
        try store.removeInterruptedCopies()
        #expect(try store.items() == [])
    }

    @Test func emptyStoreHasNoItems() throws {
        #expect(try store.items() == [])
    }
}
