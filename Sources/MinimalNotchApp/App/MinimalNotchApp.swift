import AppKit
import MinimalNotchCore
import MinimalNotchWidgets

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var coordinator: NotchCoordinator?
    private var antigravityUsage: AntigravityUsageWidget?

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
        let antigravityUsage = AntigravityUsageWidget()
        let themeApplier = AnimatedThemeTargetApplier(
            base: MacOSThemeTargetApplier(),
            transitionPerformer: ThemeRevealTransitionController()
        )
        let themeSwitcher = ThemeSwitcherWidget(
            preferences: ThemeSwitcherPreferences.load(from: .standard),
            applier: themeApplier,
            onPreferencesChanged: { $0.save(to: .standard) }
        )

        let widgets: [any NotchWidget] = [
            pomodoro,
            systemMonitor,
            antigravityUsage,
            themeSwitcher,
        ]

        let tabs: [NotchTab] = [
            NotchTab(
                id: "pomodoro",
                title: "ポモドーロ",
                iconName: "timer",
                widgetIDs: [pomodoro.id],
                expandedSize: CGSize(width: 376, height: 178)
            ),
            NotchTab(
                id: "system-monitor",
                title: "システム",
                iconName: "gauge.with.dots.needle.33percent",
                widgetIDs: [systemMonitor.id],
                expandedSize: CGSize(width: 504, height: 214)
            ),
            NotchTab(
                id: "antigravity-usage",
                title: "Antigravity",
                iconName: "sparkles",
                widgetIDs: [antigravityUsage.id],
                expandedSize: CGSize(width: 504, height: 224)
            ),
            NotchTab(
                id: "theme-switcher",
                title: "テーマ",
                iconName: "paintpalette",
                widgetIDs: [themeSwitcher.id],
                expandedSize: CGSize(width: 504, height: 312)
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
        self.antigravityUsage = antigravityUsage
    }

    func applicationWillTerminate(_ notification: Notification) {
        antigravityUsage?.store.stop()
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
