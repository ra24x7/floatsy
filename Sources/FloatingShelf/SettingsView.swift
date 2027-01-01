import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Bindable var model: ShelfModel
    let setShortcut: (Shortcut) -> Bool
    let suspendShortcut: (Bool) -> Void
    @State private var shortcut = Preferences.shortcut
    @State private var keyMonitor: Any?
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var problem: String?

    var body: some View {
        Form {
            Section {
                LabeledContent("Show or hide the shelf") {
                    Button(keyMonitor == nil ? shortcut.displayName : "Press keys…", action: toggleRecording)
                }
                Toggle("Open at login", isOn: Binding(get: { opensAtLogin }, set: { setOpensAtLogin($0) }))
                if let problem { Text(problem).foregroundStyle(.red) }
            }
            Section {
                ForEach(model.blockedApps.sorted(), id: \.self) { appID in
                    HStack {
                        Text(name(of: appID))
                        Spacer()
                        IconButton("Remove", symbol: "minus.circle") {
                            model.blockedApps = model.blockedApps.subtracting([appID])
                        }
                    }
                }
                Button("Add app…", action: addApp)
            } header: {
                Text("Blocked apps")
            } footer: {
                Text("Nothing typed or copied in these apps is saved.").foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 420, height: 480)
        .onDisappear(perform: stopRecording)
    }

    private func toggleRecording() {
        guard keyMonitor == nil else { return stopRecording() }
        problem = nil
        suspendShortcut(true)
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            record(event)
            return nil
        }
    }

    private func stopRecording() {
        guard let keyMonitor else { return }
        NSEvent.removeMonitor(keyMonitor)
        self.keyMonitor = nil
        suspendShortcut(false)
    }

    private func record(_ event: NSEvent) {
        stopRecording()
        guard let recorded = Shortcut(event: event) else {
            problem = "Use a letter or number together with ⌃, ⌥ or ⌘."
            return
        }
        guard setShortcut(recorded) else {
            problem = "\(recorded.displayName) is already in use, so the old shortcut was kept."
            return
        }
        shortcut = recorded
    }

    private func setOpensAtLogin(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            problem = nil
        } catch {
            problem = "Open at login could not be changed: \(error.localizedDescription)"
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }

    private func addApp() {
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.application]
        picker.directoryURL = URL(filePath: "/Applications")
        guard picker.runModal() == .OK, let url = picker.url,
              let appID = Bundle(url: url)?.bundleIdentifier else { return }
        model.blockedApps = model.blockedApps.union([appID])
    }

    private func name(of appID: String) -> String {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: appID)
            .map { FileManager.default.displayName(atPath: $0.path) } ?? appID
    }
}
