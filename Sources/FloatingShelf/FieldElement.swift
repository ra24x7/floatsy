@preconcurrency import ApplicationServices
import Carbon
import ShelfCore

struct FieldElement {
    struct AppIsBusy: Error {}

    private static let messagingTimeout: Float = 0.25
    private static let wakeTimeLimit = Duration.milliseconds(300)
    private static let labelAttributes = [
        kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute, "AXDOMIdentifier",
    ]

    let element: AXUIElement

    // Set on the system-wide element, the timeout applies to every element this app reads.
    static func limitWaiting() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), messagingTimeout)
    }

    static func focused(inApp processID: pid_t) throws(AppIsBusy) -> FieldElement? {
        try child(kAXFocusedUIElementAttribute, of: AXUIElementCreateApplication(processID)).map(FieldElement.init)
    }

    // Chromium only reports its focused field after something has read its element tree.
    static func wakeChromium(processID: pid_t) throws(AppIsBusy) {
        let maxElements = 300
        var queue = [AXUIElementCreateApplication(processID)]
        var next = 0
        let deadline = ContinuousClock.now + wakeTimeLimit
        while next < queue.count, next < maxElements, .now < deadline {
            let element = queue[next]
            next += 1
            guard try attribute(kAXRoleAttribute, of: element) as? String != kAXMenuBarRole else { continue }
            queue += try attribute(kAXChildrenAttribute, of: element) as? [AXUIElement] ?? []
        }
    }

    static var isSecureInputOn: Bool { IsSecureEventInputEnabled() }

    func isPasswordBox() throws(AppIsBusy) -> Bool {
        try string(kAXSubroleAttribute) == kAXSecureTextFieldSubrole
    }

    func value() throws(AppIsBusy) -> String? { try string(kAXValueAttribute) }

    func isSame(as other: FieldElement) -> Bool { CFEqual(element, other.element) }

    func context(appID: String?) throws(AppIsBusy) -> FieldContext? {
        let role = try string(kAXRoleAttribute)
        guard let role, [kAXTextFieldRole, kAXComboBoxRole, kAXTextAreaRole].contains(role) else { return nil }
        let subrole = try string(kAXSubroleAttribute)
        return FieldContext(
            appID: appID, label: try label(), isSecure: subrole == kAXSecureTextFieldSubrole || Self.isSecureInputOn,
            isMultiline: role == kAXTextAreaRole, isSearchOrAddress: subrole == kAXSearchFieldSubrole
        )
    }

    private func label() throws(AppIsBusy) -> String {
        let linked = try Self.child(kAXTitleUIElementAttribute, of: element).map(FieldElement.init)
        var parts = [try linked?.value(), try linked?.string(kAXTitleAttribute)]
        for name in Self.labelAttributes { parts.append(try string(name)) }
        return parts.compactMap(\.self).filter { !$0.isEmpty }.joined(separator: " ")
    }

    private func string(_ name: String) throws(AppIsBusy) -> String? {
        try Self.attribute(name, of: element) as? String
    }

    private static func child(_ name: String, of element: AXUIElement) throws(AppIsBusy) -> AXUIElement? {
        guard let value = try attribute(name, of: element), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func attribute(_ name: String, of element: AXUIElement) throws(AppIsBusy) -> CFTypeRef? {
        var value: CFTypeRef?
        let status = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        if status == .cannotComplete { throw AppIsBusy() }
        return status == .success ? value : nil
    }
}
