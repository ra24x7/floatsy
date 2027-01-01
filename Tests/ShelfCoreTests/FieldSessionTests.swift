import Testing
@testable import ShelfCore

@Suite struct FieldSessionTests {
    let session = FieldSession(
        field: FieldContext(appID: nil, label: "Name", isSecure: false, isMultiline: false, isSearchOrAddress: false),
        initial: "Old"
    )

    @Test func keepsInitialAndLatestValues() {
        let typed = session.reading("Ash").reading("Asha")
        #expect(typed.initial == "Old")
        #expect(typed.latest == "Asha")
    }

    @Test func keepsLastTextWhenSubmittingEmptiesTheField() {
        #expect(session.reading("Asha").reading("").latest == "Asha")
    }
}
