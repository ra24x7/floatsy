import Foundation
import Testing
@testable import ShelfCore

@Suite struct TextListTests {
    func time(_ seconds: Double) -> Date { Date(timeIntervalSinceReferenceDate: seconds) }

    func list(_ texts: String...) -> TextList {
        texts.enumerated().reduce(.empty) { $0.saving($1.element, at: time(Double($1.offset))) }
    }

    func id(_ text: String, in list: TextList) throws -> UUID {
        try #require(list.ordered.first { $0.text == text }).id
    }

    func texts(_ list: TextList) -> [String] { list.ordered.map(\.text) }

    @Test func ordersPinnedFirstThenNewest() throws {
        let three = list("a", "b", "c")
        #expect(texts(three.settingPinned(try id("a", in: three), true)) == ["a", "c", "b"])
    }

    @Test func savingSameTextMovesItUpKeepingIDAndPin() throws {
        let start = list("a", "b")
        let original = try id("a", in: start)
        let pinned = start.settingPinned(original, true).saving("a", at: time(10))
        #expect(texts(pinned) == ["a", "b"])
        #expect(pinned.ordered[0].id == original)
        #expect(pinned.ordered[0].isPinned)
        #expect(pinned.ordered[0].lastUsedAt == time(10))
    }

    @Test func usingMovesEntryUp() throws {
        let start = list("a", "b")
        #expect(texts(start.using(try id("a", in: start), at: time(10))) == ["a", "b"])
    }

    @Test func editingChangesText() throws {
        let start = list("a", "b")
        #expect(texts(start.editing(try id("a", in: start), to: " z ")) == ["b", "z"])
    }

    @Test func editingToMatchAnotherMergesAndKeepsPin() throws {
        let start = list("a", "b")
        let merged = start.settingPinned(try id("b", in: start), true).editing(try id("a", in: start), to: "b")
        #expect(texts(merged) == ["b"])
        #expect(merged.ordered.first?.isPinned == true)
    }

    @Test func editingToBlankChangesNothing() throws {
        let start = list("a")
        #expect(texts(start) == ["a"])
        #expect(start.editing(try id("a", in: start), to: "  ") == start)
    }

    @Test func removingDeletesOnlyThatEntry() throws {
        let start = list("a", "b")
        #expect(texts(start.removing(try id("a", in: start))) == ["b"])
    }

    @Test func clearingKeepsPinned() throws {
        let start = list("a", "b")
        #expect(texts(start.settingPinned(try id("a", in: start), true).clearingUnpinned()) == ["a"])
    }

    @Test func searchIgnoresCaseAndAccents() {
        let start = list("José", "आशा", "Party 🎉")
        #expect(start.matching("jose").map(\.text) == ["José"])
        #expect(start.matching("आशा").map(\.text) == ["आशा"])
        #expect(start.matching("🎉").map(\.text) == ["Party 🎉"])
    }

    @Test func emptySearchReturnsEverything() {
        #expect(list("a", "b").matching(" ").map(\.text) == ["b", "a"])
    }
}
