import Foundation

public struct TextEntry: Codable, Identifiable, Equatable, Sendable {
    public let id: UUID
    public let text: String
    public let isPinned: Bool
    public let lastUsedAt: Date

    func with(text: String? = nil, isPinned: Bool? = nil, lastUsedAt: Date? = nil) -> TextEntry {
        TextEntry(
            id: id, text: text ?? self.text, isPinned: isPinned ?? self.isPinned,
            lastUsedAt: lastUsedAt ?? self.lastUsedAt
        )
    }
}

public struct TextList: Codable, Equatable, Sendable {
    public static let empty = TextList(entries: [])

    private let entries: [TextEntry]

    public var ordered: [TextEntry] {
        entries.sorted {
            $0.isPinned == $1.isPinned ? $0.lastUsedAt > $1.lastUsedAt : $0.isPinned
        }
    }

    public func saving(_ text: String, at date: Date) -> TextList {
        if let existing = entries.first(where: { $0.text == text }) {
            return using(existing.id, at: date)
        }
        return TextList(entries: entries + [TextEntry(id: UUID(), text: text, isPinned: false, lastUsedAt: date)])
    }

    public func using(_ id: UUID, at date: Date) -> TextList {
        changing(id) { $0.with(lastUsedAt: date) }
    }

    public func settingPinned(_ id: UUID, _ isPinned: Bool) -> TextList {
        changing(id) { $0.with(isPinned: isPinned) }
    }

    public func editing(_ id: UUID, to text: String) -> TextList {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return self }
        guard let duplicate = entries.first(where: { $0.text == text && $0.id != id }) else {
            return changing(id) { $0.with(text: text) }
        }
        return removing(duplicate.id).changing(id) {
            $0.with(
                text: text, isPinned: $0.isPinned || duplicate.isPinned,
                lastUsedAt: max($0.lastUsedAt, duplicate.lastUsedAt)
            )
        }
    }

    public func removing(_ id: UUID) -> TextList {
        TextList(entries: entries.filter { $0.id != id })
    }

    public func clearingUnpinned() -> TextList {
        TextList(entries: entries.filter(\.isPinned))
    }

    public func matching(_ query: String) -> [TextEntry] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return ordered }
        return ordered.filter { $0.text.localizedStandardContains(query) }
    }

    private func changing(_ id: UUID, _ change: (TextEntry) -> TextEntry) -> TextList {
        TextList(entries: entries.map { $0.id == id ? change($0) : $0 })
    }
}
