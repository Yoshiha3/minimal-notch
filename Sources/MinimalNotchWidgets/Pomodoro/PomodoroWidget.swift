import MinimalNotchCore
import SwiftUI

@MainActor
public final class PomodoroWidget: NotchWidget {
    public let id = "pomodoro"
    public let title = "ポモドーロ"

    public let store: PomodoroStore

    public var compactItem: NotchCompactItem? {
        store.compactItem
    }

    public var onCompactItemChanged: ((NotchCompactItem?) -> Void)? {
        get { store.onCompactItemChanged }
        set { store.onCompactItemChanged = newValue }
    }

    public var onNotification: ((NotchNotification) -> Void)? {
        get { store.onNotification }
        set { store.onNotification = newValue }
    }

    public init(
        config: PomodoroConfig = .default,
        onConfigChanged: ((PomodoroConfig) -> Void)? = nil
    ) {
        self.store = PomodoroStore(config: config, onConfigChanged: onConfigChanged)
    }

    public func makeExpandedView() -> AnyView {
        AnyView(PomodoroView(store: store))
    }
}
