public struct FieldSession: Sendable, Equatable {
    public let field: FieldContext
    public let initial: String
    public let latest: String

    public init(field: FieldContext, initial: String) {
        self.init(field: field, initial: initial, latest: initial)
    }

    private init(field: FieldContext, initial: String, latest: String) {
        self.field = field
        self.initial = initial
        self.latest = latest
    }

    // Submitting a form often empties the field, so an empty value never replaces typed text.
    public func reading(_ value: String) -> FieldSession {
        value.isEmpty ? self : FieldSession(field: field, initial: initial, latest: value)
    }
}
