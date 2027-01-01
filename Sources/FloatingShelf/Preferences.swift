import Foundation
import ShelfCore

@MainActor enum Preferences {
    private static let defaults = UserDefaults.standard

    static var shortcut: Shortcut {
        get {
            defaults.data(forKey: "shortcut").flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) }
                ?? .standard
        }
        set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "shortcut") }
    }

    static var blockedApps: Set<String> {
        get { defaults.stringArray(forKey: "blockedApps").map(Set.init) ?? CaptureRules.defaultBlockedApps }
        set { defaults.set(newValue.sorted(), forKey: "blockedApps") }
    }

    static var expandedHeight: Double? {
        get { defaults.object(forKey: "expandedHeight") as? Double }
        set { defaults.set(newValue, forKey: "expandedHeight") }
    }

    static var isFloating: Bool {
        get { defaults.object(forKey: "isFloating") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "isFloating") }
    }
}
