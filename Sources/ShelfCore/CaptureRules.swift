import Foundation

public struct FieldContext: Sendable, Equatable {
    public let appID: String?
    public let label: String
    public let isSecure, isMultiline, isSearchOrAddress: Bool

    public init(appID: String?, label: String, isSecure: Bool, isMultiline: Bool, isSearchOrAddress: Bool) {
        self.appID = appID
        self.label = label
        self.isSecure = isSecure
        self.isMultiline = isMultiline
        self.isSearchOrAddress = isSearchOrAddress
    }
}

public struct CaptureRules: Sendable {
    public static let defaultBlockedApps: Set<String> = [
        "com.1password.1password", "com.agilebits.onepassword7", "com.bitwarden.desktop",
        "com.apple.Passwords", "com.apple.keychainaccess",
        "com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable", "com.mitchellh.ghostty",
    ]

    private static let typedLength = 2...100
    private static let maxCopiedLength = 10_000
    private static let cardLength = 13...19
    private static let sensitiveLabels = [
        "otp", "one time code", "verification code", "security code", "cvv", "cvv2", "cvc", "cvc2", "password", "passcode",
    ]
    private static let searchLabel = "search"

    private let blockedApps: Set<String>

    public init(blockedApps: Set<String>) {
        self.blockedApps = blockedApps
    }

    public func typedText(initial: String, final: String, field: FieldContext) -> String? {
        guard !field.isSecure, !field.isMultiline, !field.isSearchOrAddress,
              !isBlocked(field.appID), !Self.isExcluded(label: field.label) else { return nil }
        let text = Self.trimmed(final)
        guard text != Self.trimmed(initial), Self.typedLength.contains(text.count),
              !text.contains(where: \.isNewline), !Self.isCardNumber(text) else { return nil }
        return text
    }

    public func copiedText(_ text: String, appIDs: Set<String>, isConcealed: Bool) -> String? {
        guard !isConcealed, appIDs.isDisjoint(with: blockedApps) else { return nil }
        let text = Self.trimmed(text)
        guard !text.isEmpty, text.count <= Self.maxCopiedLength, !Self.isCardNumber(text) else { return nil }
        return text
    }

    private func isBlocked(_ appID: String?) -> Bool {
        appID.map(blockedApps.contains) ?? false
    }

    private static func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func isExcluded(label: String) -> Bool {
        let words = label.replacing(/([a-z])([A-Z])/) { "\($0.1) \($0.2)" }.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: " ")
        // VS Code's built-in terminal looks like a text field labelled "Terminal 1, zsh …".
        if words.hasPrefix("terminal "), words.split(separator: " ")[1].allSatisfy(\.isNumber) { return true }
        return (sensitiveLabels + [searchLabel]).contains { " \(words) ".contains(" \($0) ") }
    }

    private static func isCardNumber(_ text: String) -> Bool {
        let characters = text.filter { $0 != " " && $0 != "-" }
        let digits = characters.compactMap(\.wholeNumberValue)
        guard digits.count == characters.count, cardLength.contains(digits.count) else { return false }
        return passesLuhnCheck(digits)
    }

    private static func passesLuhnCheck(_ digits: [Int]) -> Bool {
        let sum = digits.reversed().enumerated().reduce(0) { total, item in
            guard !item.offset.isMultiple(of: 2) else { return total + item.element }
            let doubled = item.element * 2
            return total + (doubled > 9 ? doubled - 9 : doubled)
        }
        return sum.isMultiple(of: 10)
    }
}
