import AppKit
import MinimalNotchCore
import MinimalNotchWidgets

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var coordinator: NotchCoordinator?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let widgets: [any NotchWidget] = [
            PomodoroWidget()
        ]

        let coordinator = NotchCoordinator(
            config: .default,
            widgets: widgets,
            onQuit: {
                NSApp.terminate(nil)
            }
        )
        coordinator.start()
        self.coordinator = coordinator
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator?.stop()
    }
}

@main
struct MinimalNotchEntry {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}
