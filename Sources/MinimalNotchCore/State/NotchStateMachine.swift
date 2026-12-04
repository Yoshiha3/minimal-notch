import Foundation

public enum NotchMode: Equatable, Sendable {
    case hidden
    case compact
    case expanded
    case notifying(NotchNotification)
}

public struct NotchState: Equatable, Sendable {
    public var mode: NotchMode
    public var isHovering: Bool
    public var compactItems: [NotchCompactItem]

    public init(
        mode: NotchMode = .hidden,
        isHovering: Bool = false,
        compactItems: [NotchCompactItem] = []
    ) {
        self.mode = mode
        self.isHovering = isHovering
        self.compactItems = compactItems
    }
}

public enum NotchEvent: Equatable, Sendable {
    case hoverChanged(Bool)
    case compactItemsChanged([NotchCompactItem])
    case notificationReceived(NotchNotification)
    case notificationExpired(UUID)
}

public enum NotchEffect: Equatable, Sendable {
    case scheduleNotificationDismiss(id: UUID, after: TimeInterval)
    case cancelNotificationDismiss
    case playNotificationSound
}

public enum NotchStateMachine {
    public static func reduce(
        state: NotchState,
        event: NotchEvent
    ) -> (state: NotchState, effects: [NotchEffect]) {
        var next = state
        var effects: [NotchEffect] = []

        switch event {
        case .hoverChanged(let hovering):
            next.isHovering = hovering
            if hovering {
                if case .notifying = state.mode {
                    effects.append(.cancelNotificationDismiss)
                }
                next.mode = .expanded
            } else {
                if case .expanded = state.mode {
                    next.mode = restingMode(compactItems: next.compactItems)
                }
            }

        case .compactItemsChanged(let items):
            next.compactItems = items
            switch state.mode {
            case .hidden, .compact:
                next.mode = restingMode(compactItems: items)
            case .expanded, .notifying:
                break
            }

        case .notificationReceived(let notification):
            if notification.playsSound {
                effects.append(.playNotificationSound)
            }
            if case .expanded = state.mode {
                // 既に展開中の場合はパネルを縮小せず操作を維持する
                break
            }
            next.mode = .notifying(notification)
            effects.append(.scheduleNotificationDismiss(id: notification.id, after: notification.duration))

        case .notificationExpired(let id):
            if case .notifying(let active) = state.mode, active.id == id {
                next.mode = restingMode(compactItems: next.compactItems)
            }
        }

        return (next, effects)
    }

    private static func restingMode(compactItems: [NotchCompactItem]) -> NotchMode {
        compactItems.isEmpty ? .hidden : .compact
    }
}
