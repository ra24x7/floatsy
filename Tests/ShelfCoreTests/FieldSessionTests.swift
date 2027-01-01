import Testing
@testable import ShelfCore

@Suite struct FieldSessionTests {
    func field(_ label: String) -> FieldContext {
        FieldContext(appID: nil, label: label, isSecure: false, isMultiline: false, isSearchOrAddress: false)
    }

    func typing(_ values: String..., from initial: String = "") -> FieldSession {
        values.reduce(FieldSession(field: field("Name"), initial: initial)) { $0.reading($1, in: field("Name")).current }
    }

    @Test func keepsInitialAndLatestValues() {
        let typed = typing("Ash", "Asha", from: "Old")
        #expect(typed.initial == "Old")
        #expect(typed.latest == "Asha")
    }

    @Test func keepsLastTextWhenSubmittingEmptiesTheField() {
        #expect(typing("Asha", "").latest == "Asha")
    }

    @Test func finishesFirstEntryWhenNewTextFollowsAnEmptiedField() {
        let next = typing("98765", "").reading("4", in: field("Enter OTP"))
        #expect(next.finished?.latest == "98765")
        #expect(next.finished?.field.label == "Name")
        #expect(next.current.initial == "")
        #expect(next.current.latest == "4")
        #expect(next.current.field.label == "Enter OTP")
    }

    @Test func finishesNothingWhileTypingContinues() {
        #expect(typing("Ash").reading("Asha", in: field("Name")).finished == nil)
    }

    @Test func usesNewestLabelForTheSameText() {
        #expect(typing("482").reading("4829", in: field("Enter OTP")).current.field.label == "Enter OTP")
    }
}
