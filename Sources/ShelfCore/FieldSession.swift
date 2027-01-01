public struct FieldSession: Sendable, Equatable {
    public let field: FieldContext
    public let initial: String
    public let latest: String
    private let isEmptied: Bool

    public init(field: FieldContext, initial: String) {
        self.init(field: field, initial: initial, latest: initial, isEmptied: false)
    }

    private init(field: FieldContext, initial: String, latest: String, isEmptied: Bool) {
        self.field = field
        self.initial = initial
        self.latest = latest
        self.isEmptied = isEmptied
    }

    // Submitting often empties a field, and some forms then reuse it for the next question.
    public func reading(_ value: String, in field: FieldContext) -> (finished: FieldSession?, current: FieldSession) {
        if value.isEmpty {
            return (nil, FieldSession(field: self.field, initial: initial, latest: latest, isEmptied: !latest.isEmpty))
        }
        if isEmptied {
            return (self, FieldSession(field: field, initial: "", latest: value, isEmptied: false))
        }
        return (nil, FieldSession(field: field, initial: initial, latest: value, isEmptied: false))
    }
}
