import MinimalNotchCore
import SwiftUI

@MainActor
public final class SystemMonitorWidget: NotchWidget {
    public let id = "system-monitor"
    public let title = "システム"
    public let compactItem: NotchCompactItem? = nil

    public var onCompactItemChanged: ((NotchCompactItem?) -> Void)?
    public var onNotification: ((NotchNotification) -> Void)?

    public let store: SystemMonitorStore

    public init(store: SystemMonitorStore = SystemMonitorStore()) {
        self.store = store
    }

    public func makeExpandedView() -> AnyView {
        AnyView(SystemMonitorView(store: store))
    }
}
