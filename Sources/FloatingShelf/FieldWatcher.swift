import AppKit
@preconcurrency import ApplicationServices
import ShelfCore

@MainActor final class FieldWatcher {
    private struct Tracked {
        let element: FieldElement
        let appID: String?
        let observer: AXObserver?
        let session: FieldSession
    }

    private static let interval = 0.1
    private static let idleAfter = 1.0
    private static let wakeDelay = 2.0
    private static let busyDelay = 1.0
    private static let maxPasswordBoxes = 50
    private static let chromiumApps = [
        "com.google.Chrome", "org.chromium.Chromium", "com.microsoft.edgemac", "com.brave.Browser",
        "company.thebrowser.Browser", "com.vivaldi.Vivaldi", "com.operasoftware.Opera",
    ]

    static var hasPermission: Bool { AXIsProcessTrusted() }

    private let model: ShelfModel
    private var timer: Timer?
    private var tracked: Tracked?
    private var passwordBoxes: [FieldElement] = []
    private var lastWake = Date.distantPast
    private var retryAt = Date.distantPast

    init(model: ShelfModel) {
        self.model = model
    }

    func start() {
        FieldElement.limitWaiting()
        timer = Timer.scheduledTimer(withTimeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        stopTracking()
    }

    // Fields only change when the user does something, so nothing is read while they are away.
    private var isUserIdle: Bool {
        guard let anyInput = CGEventType(rawValue: ~0) else { return false }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput) > Self.idleAfter
    }

    private func check() {
        guard !isUserIdle || model.isPaused else { return }
        let hasPermission = Self.hasPermission
        if model.canReadFields != hasPermission { model.canReadFields = hasPermission }
        guard hasPermission, !model.isPaused else { return stopTracking() }
        guard let app = NSWorkspace.shared.frontmostApplication, app != .current,
              !model.blockedApps.contains(app.bundleIdentifier ?? "") else { return finish() }
        retryingWhenBusy { () throws(FieldElement.AppIsBusy) in try follow(app) }
    }

    // A slow reply says nothing about the field, so the entry being typed is kept until the app answers.
    private func retryingWhenBusy(_ work: () throws(FieldElement.AppIsBusy) -> Void) {
        guard Date.now >= retryAt else { return }
        do {
            try work()
        } catch {
            retryAt = .now + Self.busyDelay
        }
    }

    private func follow(_ app: NSRunningApplication) throws(FieldElement.AppIsBusy) {
        guard let focused = try focusedElement(in: app) else { return finish() }
        if let tracked, tracked.element.isSame(as: focused) { return try readTracked() }
        finish()
        try track(focused, in: app)
    }

    private func focusedElement(in app: NSRunningApplication) throws(FieldElement.AppIsBusy) -> FieldElement? {
        if let focused = try FieldElement.focused(inApp: app.processIdentifier) { return focused }
        let appID = app.bundleIdentifier ?? ""
        guard Self.chromiumApps.contains(where: appID.hasPrefix),
              Date.now.timeIntervalSince(lastWake) > Self.wakeDelay else { return nil }
        lastWake = .now
        try FieldElement.wakeChromium(processID: app.processIdentifier)
        return nil
    }

    private func track(_ element: FieldElement, in app: NSRunningApplication) throws(FieldElement.AppIsBusy) {
        guard try !isOrWasPasswordBox(element), let context = try element.context(appID: app.bundleIdentifier),
              !context.isSecure, !context.isMultiline, let value = try element.value() else { return }
        tracked = Tracked(
            element: element, appID: app.bundleIdentifier,
            observer: observeChanges(of: element, processID: app.processIdentifier),
            session: FieldSession(field: context, initial: value)
        )
    }

    // "Show password" turns a password box into an ordinary field, so it stays off limits once seen.
    private func isOrWasPasswordBox(_ element: FieldElement) throws(FieldElement.AppIsBusy) -> Bool {
        if passwordBoxes.contains(where: element.isSame) { return true }
        guard try element.isPasswordBox() else { return false }
        passwordBoxes = [element] + passwordBoxes.prefix(Self.maxPasswordBoxes - 1)
        return true
    }

    private func readTracked() throws(FieldElement.AppIsBusy) {
        guard let tracked else { return }
        guard !FieldElement.isSecureInputOn, try !isOrWasPasswordBox(tracked.element) else { return stopTracking() }
        guard let value = try tracked.element.value() else { return finish() }
        guard value != tracked.session.latest else { return }
        guard let context = try tracked.element.context(appID: tracked.appID) else { return finish() }
        let (finished, current) = tracked.session.reading(value, in: context)
        self.tracked = Tracked(
            element: tracked.element, appID: tracked.appID, observer: tracked.observer, session: current
        )
        if let finished { model.saveTyped(finished) }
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
            MainActor.assumeIsolated { watcher.retryingWhenBusy { () throws(FieldElement.AppIsBusy) in try watcher.readTracked() } }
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
