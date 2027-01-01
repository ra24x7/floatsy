import AppKit
import Carbon

struct Shortcut: Codable, Equatable {
    let keyCode: UInt32
    let modifiers: UInt32
    let keyName: String

    static let standard = Shortcut(
        keyCode: UInt32(kVK_ANSI_S), modifiers: UInt32(controlKey | optionKey), keyName: "S"
    )

    private static let modifierKeys: [(flag: NSEvent.ModifierFlags, carbon: Int, symbol: String)] = [
        (.control, controlKey, "⌃"), (.option, optionKey, "⌥"), (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘"),
    ]

    var displayName: String {
        Self.modifierKeys.filter { modifiers & UInt32($0.carbon) != 0 }.map(\.symbol).joined() + keyName
    }

    init(keyCode: UInt32, modifiers: UInt32, keyName: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyName = keyName
    }

    init?(event: NSEvent) {
        let flags = event.modifierFlags
        guard !flags.isDisjoint(with: [.control, .option, .command]),
              let name = event.characters(byApplyingModifiers: [])?.uppercased(),
              !name.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)).isEmpty
        else { return nil }
        let carbon = Self.modifierKeys.filter { flags.contains($0.flag) }.reduce(0) { $0 | $1.carbon }
        self.init(keyCode: UInt32(event.keyCode), modifiers: UInt32(carbon), keyName: name)
    }
}

@MainActor final class HotKey {
    private static let signature: OSType = 0x5348_4C46

    private let action: () -> Void
    private var registration: EventHotKeyRef?
    private var registered: Shortcut?

    init(action: @escaping () -> Void) {
        self.action = action
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            guard let context else { return OSStatus(eventNotHandledErr) }
            let hotKey = Unmanaged<HotKey>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { hotKey.action() }
            return noErr
        }, 1, &pressed, Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    func register(_ shortcut: Shortcut) -> Bool {
        let previous = registered
        unregister()
        if activate(shortcut) { return true }
        if let previous { _ = activate(previous) }
        return false
    }

    func unregister() {
        if let registration { UnregisterEventHotKey(registration) }
        registration = nil
        registered = nil
    }

    private func activate(_ shortcut: Shortcut) -> Bool {
        let status = RegisterEventHotKey(
            shortcut.keyCode, shortcut.modifiers, EventHotKeyID(signature: Self.signature, id: 1),
            GetApplicationEventTarget(), OptionBits(kEventHotKeyExclusive), &registration
        )
        guard status == noErr else { return false }
        registered = shortcut
        return true
    }
}
