import SwiftUI
import TaskCore

@main
struct TaskTrackerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Task Tracker", id: "main") {
            MainWindow()
                .environment(delegate.model)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1080, height: 760)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Task") { delegate.model.focusComposer() }.keyboardShortcut("n")
            }
            CommandGroup(replacing: .undoRedo) {
                Button("Undo Delete") { delegate.model.undoDelete() }
                    .keyboardShortcut("z")
                    .disabled(delegate.model.deleted == nil)
            }
            CommandGroup(after: .toolbar) {
                Button("Show Today") { delegate.model.select(nil) }.keyboardShortcut("t")
                Button("Previous Day") { delegate.model.step(-1) }.keyboardShortcut("[")
                Button("Next Day") { delegate.model.step(1) }.keyboardShortcut("]")
            }
        }

        MenuBarExtra {
            MenuBarView().environment(delegate.model)
        } label: {
            MenuBarLabel(model: delegate.model)
        }
        .menuBarExtraStyle(.window)

        SwiftUI.Settings {
            SettingsView().environment(delegate.model)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel.launch()

    func applicationWillFinishLaunching(_ notification: Notification) {
        // Must be in place before launch ends, or a click on an alert that opened the app is lost.
        model.macAlerts.activate()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let event = NSAppleEventManager.shared().currentAppleEvent
        let atLogin = event?.eventID == kAEOpenApplication
            && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if atLogin {
            // Start quietly in the menu bar.
            DispatchQueue.main.async { NSApp.windows.filter(\.canBecomeMain).forEach { $0.close() } }
        }
        model.openAtLoginOnFirstRun()
        #if DEBUG
        Snapshot.runIfRequested(model: model)
        #endif
    }

    func applicationDidBecomeActive(_ notification: Notification) { model.checkPhone() }

    /// Clicking the Dock icon, or opening the app again while it runs.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { model.openMainWindow() }
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
