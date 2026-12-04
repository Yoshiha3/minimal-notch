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
    public var isPinned: Bool
    public var selectedTabID: String?
    public var compactItems: [NotchCompactItem]

    public var acceptsMouseEvents: Bool {
        switch mode {
        case .expanded, .notifying:
            isHovering
        case .hidden, .compact:
            false
        }
    }

    public init(
        mode: NotchMode = .hidden,
        isHovering: Bool = false,
        isPinned: Bool = false,
        selectedTabID: String? = nil,
        compactItems: [NotchCompactItem] = []
    ) {
        self.mode = mode
        self.isHovering = isHovering
        self.isPinned = isPinned
        self.selectedTabID = selectedTabID
        self.compactItems = compactItems
    }
}

public enum NotchEvent: Equatable, Sendable {
    case hoverChanged(Bool)
    case compactItemsChanged([NotchCompactItem])
    case notificationReceived(NotchNotification)
    case notificationExpired(UUID)
    case togglePin
    case setPinned(Bool)
    case selectTab(String)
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
                if case .expanded = state.mode, !next.isPinned {
                    next.mode = restingMode(compactItems: next.compactItems)
                }
            }

        case .togglePin:
            applyPinned(!state.isPinned, from: state, next: &next, effects: &effects)

        case .setPinned(let pinned):
            applyPinned(pinned, from: state, next: &next, effects: &effects)

        case .selectTab(let tabID):
            next.selectedTabID = tabID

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

    private static func applyPinned(
        _ pinned: Bool,
        from state: NotchState,
        next: inout NotchState,
        effects: inout [NotchEffect]
    ) {
        next.isPinned = pinned
        if pinned {
            if case .notifying = state.mode {
                effects.append(.cancelNotificationDismiss)
            }
            next.mode = .expanded
        } else if case .expanded = state.mode, !next.isHovering {
            next.mode = restingMode(compactItems: next.compactItems)
        }
    }

    private static func restingMode(compactItems: [NotchCompactItem]) -> NotchMode {
        compactItems.isEmpty ? .hidden : .compact
    }
}
