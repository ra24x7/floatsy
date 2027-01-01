import Testing
@testable import ShelfCore

@Suite struct CaptureRulesTests {
    let rules = CaptureRules(blockedApps: ["com.example.blocked"])

    func field(
        _ label: String = "Name", appID: String? = "com.example.browser",
        secure: Bool = false, multiline: Bool = false, search: Bool = false
    ) -> FieldContext {
        FieldContext(appID: appID, label: label, isSecure: secure, isMultiline: multiline, isSearchOrAddress: search)
    }

    @Test(arguments: [
        "Asha Rao", "आशा", "José 🎉", "ab", String(repeating: "x", count: 100), "+91 98765 43210", "14/03/2027",
    ])
    func savesTypedText(_ text: String) {
        #expect(rules.typedText(initial: "", final: text, field: field()) == text)
    }

    @Test func trimsTypedText() {
        #expect(rules.typedText(initial: "", final: "  Asha Rao ", field: field()) == "Asha Rao")
    }

    @Test(arguments: ["Prefilled City", "Prefilled City "])
    func ignoresUnchangedText(_ final: String) {
        #expect(rules.typedText(initial: "Prefilled City", final: final, field: field()) == nil)
    }

    @Test(arguments: ["", "   ", "x", String(repeating: "x", count: 101), "two\nlines"])
    func ignoresTypedTextOfWrongLengthOrShape(_ text: String) {
        #expect(rules.typedText(initial: "", final: text, field: field()) == nil)
    }

    @Test func ignoresExcludedFields() {
        let excluded = [
            field(secure: true), field(multiline: true), field(search: true), field(appID: "com.example.blocked"),
        ]
        for context in excluded {
            #expect(rules.typedText(initial: "", final: "Asha Rao", field: context) == nil)
        }
    }

    @Test(arguments: [
        "OTP", "Enter otp:", "One-time code", "VERIFICATION CODE", "cvv", "CVC", "Security code",
        "Password", "Confirm password", "Passcode", "CVV2", "cvc2", "userPassword", "one_time_code",
    ])
    func ignoresSensitiveLabels(_ label: String) {
        #expect(rules.typedText(initial: "", final: "482913", field: field(label)) == nil)
    }

    @Test(arguments: ["smart search field", "Address and search bar", "Search products"])
    func ignoresSearchAndAddressLabels(_ label: String) {
        #expect(rules.typedText(initial: "", final: "cheap flights", field: field(label)) == nil)
    }

    @Test func ignoresTerminalsInsideEditors() {
        let terminal = field("Terminal 1, zsh Use ⌥F1 for terminal accessibility help")
        #expect(rules.typedText(initial: "", final: "export KEY=abc", field: terminal) == nil)
    }

    @Test(arguments: ["PIN code", "Shotput", "", "Departure terminal", "Address", "Research topic"])
    func savesFieldsWithHarmlessLabels(_ label: String) {
        #expect(rules.typedText(initial: "", final: "411001", field: field(label)) == "411001")
    }

    @Test(arguments: ["4111 1111 1111 1111", "4111-1111-1111-1111", "4111111111111111"])
    func ignoresCardNumbers(_ card: String) {
        #expect(rules.typedText(initial: "", final: card, field: field()) == nil)
        #expect(rules.copiedText(card, appIDs: [], isConcealed: false) == nil)
    }

    @Test func savesLongNumberThatFailsCardCheck() {
        #expect(rules.copiedText("4111 1111 1111 1112", appIDs: [], isConcealed: false) == "4111 1111 1111 1112")
    }

    @Test func savesCopiedTextUpToLimit() {
        let longest = String(repeating: "x", count: 10_000)
        #expect(rules.copiedText(longest, appIDs: [], isConcealed: false) == longest)
        #expect(rules.copiedText(longest + "x", appIDs: [], isConcealed: false) == nil)
    }

    @Test func ignoresBlankConcealedAndBlockedCopies() {
        #expect(rules.copiedText(" \n ", appIDs: [], isConcealed: false) == nil)
        #expect(rules.copiedText("secret", appIDs: [], isConcealed: true) == nil)
        #expect(rules.copiedText("text", appIDs: ["com.example.browser", "com.example.blocked"], isConcealed: false) == nil)
    }

    @Test func blocksPasswordManagersAndTerminalsByDefault() {
        #expect(CaptureRules.defaultBlockedApps.isSuperset(of: [
            "com.1password.1password", "com.bitwarden.desktop", "com.apple.Passwords", "com.apple.keychainaccess",
            "com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable", "com.mitchellh.ghostty",
        ]))
    }
}
