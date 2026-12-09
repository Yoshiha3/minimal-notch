import AppKit
import MinimalNotchCore
import MinimalNotchWidgets

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var coordinator: NotchCoordinator?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if isAnotherInstanceRunning() {
            NSApp.terminate(nil)
            return
        }

        NSApp.setActivationPolicy(.accessory)

        let pomodoro = PomodoroWidget(
            config: PomodoroConfig.load(from: .standard),
            onConfigChanged: { $0.save(to: .standard) }
        )
        let systemMonitor = SystemMonitorWidget()

        let widgets: [any NotchWidget] = [
            pomodoro,
            systemMonitor,
        ]

        let tabs: [NotchTab] = [
            NotchTab(
                id: "pomodoro",
                title: "ポモドーロ",
                iconName: "timer",
                widgetIDs: [pomodoro.id],
                expandedSize: CGSize(width: 340, height: 178)
            ),
            NotchTab(
                id: "system-monitor",
                title: "システム",
                iconName: "gauge.with.dots.needle.33percent",
                widgetIDs: [systemMonitor.id],
                expandedSize: CGSize(width: 504, height: 198)
            ),
        ]

        let coordinator = NotchCoordinator(
            config: .default,
            tabs: tabs,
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

    private func isAnotherInstanceRunning() -> Bool {
        guard let bundleID = Bundle.main.bundleIdentifier else { return false }
        let currentPID = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication
            .runningApplications(withBundleIdentifier: bundleID)
            .contains { $0.processIdentifier != currentPID }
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
