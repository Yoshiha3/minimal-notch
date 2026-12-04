import AppKit
import MinimalNotchCore
import MinimalNotchWidgets

@MainActor
final class NotchCoordinator {
    private let config: NotchConfig
    private let widgets: [any NotchWidget]
    private let windowController: NotchWindowController
    private let soundPlayer: any SoundPlaying

    private var layout: NotchLayout?
    private var state = NotchState()
    private var mouseTracker: MouseTracker?
    private var notificationDismissTask: Task<Void, Never>?
    private var screenObserver: NSObjectProtocol?

    init(
        config: NotchConfig = .default,
        widgets: [any NotchWidget],
        soundPlayer: any SoundPlaying = SystemSoundPlayer(),
        onQuit: @escaping () -> Void
    ) {
        self.config = config
        self.widgets = widgets
        self.soundPlayer = soundPlayer
        self.windowController = NotchWindowController(widgets: widgets, onQuit: onQuit)
    }

    func start() {
        bindWidgets()
        refreshScreenLayout()
        observeScreenChanges()

        let tracker = MouseTracker { [weak self] point in
            self?.handleMouseMoved(to: point)
        }
        tracker.start()
        self.mouseTracker = tracker
    }

    func stop() {
        mouseTracker?.stop()
        mouseTracker = nil
        notificationDismissTask?.cancel()
        notificationDismissTask = nil
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
            self.screenObserver = nil
        }
    }

    private func bindWidgets() {
        for widget in widgets {
            widget.onCompactItemChanged = { [weak self] _ in
                self?.syncCompactItems()
            }
            widget.onNotification = { [weak self] notification in
                self?.dispatch(.notificationReceived(notification))
            }
        }
        syncCompactItems()
    }

    private func syncCompactItems() {
        let items = widgets.compactMap(\.compactItem)
        dispatch(.compactItemsChanged(items))
    }

    private func refreshScreenLayout() {
        layout = ScreenDetector.detectNotchLayout(config: config)
        windowController.updateLayout(layout)
        windowController.render(state: state)
    }

    private func observeScreenChanges() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshScreenLayout()
            }
        }
    }

    private func handleMouseMoved(to point: CGPoint) {
        guard let layout else { return }
        let isInside = NotchGeometry.hitTest(point: point, layout: layout, mode: state.mode)
        guard isInside != state.isHovering else { return }
        dispatch(.hoverChanged(isInside))
    }

    private func dispatch(_ event: NotchEvent) {
        let (nextState, effects) = NotchStateMachine.reduce(state: state, event: event)
        let didStateChange = nextState != state
        state = nextState

        if didStateChange {
            windowController.render(state: state)
        }

        for effect in effects {
            handleEffect(effect)
        }
    }

    private func handleEffect(_ effect: NotchEffect) {
        switch effect {
        case .playNotificationSound:
            soundPlayer.playNotification()

        case .cancelNotificationDismiss:
            notificationDismissTask?.cancel()
            notificationDismissTask = nil

        case .scheduleNotificationDismiss(let id, let duration):
            notificationDismissTask?.cancel()
            notificationDismissTask = Task { [weak self] in
                do {
                    try await Task.sleep(for: .seconds(duration))
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                self?.dispatch(.notificationExpired(id))
            }
        }
    }
}
