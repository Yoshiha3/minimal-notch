import MinimalNotchCore
import SwiftUI

@MainActor
public final class AntigravityUsageWidget: NotchWidget {
    public let id = "antigravity-usage"
    public let title = "Antigravity"
    public let compactItem: NotchCompactItem? = nil

    public var onCompactItemChanged: ((NotchCompactItem?) -> Void)?
    public var onNotification: ((NotchNotification) -> Void)?

    public let store: AntigravityUsageStore

    public init(store: AntigravityUsageStore = AntigravityUsageStore()) {
        self.store = store
    }

    public func makeExpandedView() -> AnyView {
        AnyView(AntigravityUsageView(store: store))
    }
}
