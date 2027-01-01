@preconcurrency import ApplicationServices
import Carbon
import ShelfCore

struct FieldElement {
    private static let messagingTimeout: Float = 0.25
    private static let labelAttributes = [
        kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute, "AXDOMIdentifier",
    ]

    let element: AXUIElement

    static func focused(inApp processID: pid_t) -> FieldElement? {
        let app = AXUIElementCreateApplication(processID)
        AXUIElementSetMessagingTimeout(app, messagingTimeout)
        return child(kAXFocusedUIElementAttribute, of: app).map(FieldElement.init)
    }

    // Chromium only reports its focused field after something has read its element tree.
    static func wakeChromium(processID: pid_t) {
        let maxElements = 300
        var queue = [AXUIElementCreateApplication(processID)]
        var next = 0
        while next < queue.count, next < maxElements {
            let element = queue[next]
            next += 1
            guard attribute(kAXRoleAttribute, of: element) as? String != kAXMenuBarRole else { continue }
            queue += attribute(kAXChildrenAttribute, of: element) as? [AXUIElement] ?? []
        }
    }

    var isSecure: Bool {
        string(kAXSubroleAttribute) == kAXSecureTextFieldSubrole || IsSecureEventInputEnabled()
    }

    var value: String? { string(kAXValueAttribute) }

    func isSame(as other: FieldElement) -> Bool { CFEqual(element, other.element) }

    func context(appID: String?) -> FieldContext? {
        let role = string(kAXRoleAttribute)
        guard let role, [kAXTextFieldRole, kAXComboBoxRole, kAXTextAreaRole].contains(role) else { return nil }
        return FieldContext(
            appID: appID, label: label, isSecure: isSecure, isMultiline: role == kAXTextAreaRole,
            isSearchOrAddress: string(kAXSubroleAttribute) == kAXSearchFieldSubrole
        )
    }

    private var label: String {
        let linked = Self.child(kAXTitleUIElementAttribute, of: element).map(FieldElement.init)
        let parts = Self.labelAttributes.map(string) + [linked?.value, linked?.string(kAXTitleAttribute)]
        return parts.compactMap(\.self).filter { !$0.isEmpty }.joined(separator: " ")
    }

    private func string(_ name: String) -> String? {
        Self.attribute(name, of: element) as? String
    }

    private static func child(_ name: String, of element: AXUIElement) -> AXUIElement? {
        guard let value = attribute(name, of: element), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private static func attribute(_ name: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }
}
