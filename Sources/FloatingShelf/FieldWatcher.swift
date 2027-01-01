import AppKit
@preconcurrency import ApplicationServices
import ShelfCore

@MainActor final class FieldWatcher {
    private struct Tracked {
        let element: FieldElement
        let observer: AXObserver?
        let session: FieldSession
    }

    private static let interval = 0.1
    private static let wakeDelay = 2.0
    private static let maxWakeAttempts = 5
    private static let chromiumApps = [
        "com.google.Chrome", "org.chromium.Chromium", "com.microsoft.edgemac", "com.brave.Browser",
        "company.thebrowser.Browser", "com.vivaldi.Vivaldi", "com.operasoftware.Opera",
    ]

    static var hasPermission: Bool { AXIsProcessTrusted() }

    private let model: ShelfModel
    private var timer: Timer?
    private var tracked: Tracked?
    private var currentApp: pid_t = 0
    private var wakeAttempts = 0
    private var lastWake = Date.distantPast

    init(model: ShelfModel) {
        self.model = model
    }

    func start() {
        timer = Timer.scheduledTimer(withTimeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        stopTracking()
    }

    private func check() {
        let hasPermission = Self.hasPermission
        if model.canReadFields != hasPermission { model.canReadFields = hasPermission }
        guard hasPermission, !model.isPaused else { return stopTracking() }
        guard let app = NSWorkspace.shared.frontmostApplication, app != .current,
              !model.blockedApps.contains(app.bundleIdentifier ?? "") else { return finish() }
        guard let focused = focusedElement(in: app) else { return finish() }
        if let tracked, tracked.element.isSame(as: focused) { return readTracked() }
        finish()
        track(focused, in: app)
    }

    private func focusedElement(in app: NSRunningApplication) -> FieldElement? {
        let processID = app.processIdentifier
        if processID != currentApp {
            currentApp = processID
            wakeAttempts = 0
        }
        if let focused = FieldElement.focused(inApp: processID) { return focused }
        let appID = app.bundleIdentifier ?? ""
        guard Self.chromiumApps.contains(where: appID.hasPrefix), wakeAttempts < Self.maxWakeAttempts,
              Date.now.timeIntervalSince(lastWake) > Self.wakeDelay else { return nil }
        wakeAttempts += 1
        lastWake = .now
        FieldElement.wakeChromium(processID: processID)
        return nil
    }

    private func track(_ element: FieldElement, in app: NSRunningApplication) {
        guard let context = element.context(appID: app.bundleIdentifier), !context.isSecure, !context.isMultiline,
              let value = element.value else { return }
        tracked = Tracked(
            element: element, observer: observeChanges(of: element, processID: app.processIdentifier),
            session: FieldSession(field: context, initial: value)
        )
    }

    private func readTracked() {
        guard let tracked else { return }
        guard !tracked.element.isSecure else { return stopTracking() }
        guard let value = tracked.element.value else { return finish() }
        self.tracked = Tracked(
            element: tracked.element, observer: tracked.observer, session: tracked.session.reading(value)
        )
    }

    private func finish() {
        guard let session = tracked?.session else { return }
        stopTracking()
        model.saveTyped(session)
    }

    private func stopTracking() {
        if let observer = tracked?.observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        }
        tracked = nil
    }

    // Catches the last keystrokes when a form is submitted between two checks.
    private func observeChanges(of element: FieldElement, processID: pid_t) -> AXObserver? {
        var observer: AXObserver?
        let status = AXObserverCreate(processID, { _, _, _, context in
            guard let context else { return }
            let watcher = Unmanaged<FieldWatcher>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { watcher.readTracked() }
        }, &observer)
        guard status == .success, let observer else { return nil }
        AXObserverAddNotification(
            observer, element.element, kAXValueChangedNotification as CFString,
            Unmanaged.passUnretained(self).toOpaque()
        )
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
        return observer
    }
}
