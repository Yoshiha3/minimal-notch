import CoreGraphics
import Foundation

public struct NotchCompactItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let iconName: String
    public let text: String
    public let isDimmed: Bool

    public init(id: String, iconName: String, text: String, isDimmed: Bool = false) {
        self.id = id
        self.iconName = iconName
        self.text = text
        self.isDimmed = isDimmed
    }
}

public struct NotchNotification: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let iconName: String
    public let title: String
    public let subtitle: String?
    public let duration: TimeInterval
    public let playsSound: Bool

    public init(
        id: UUID = UUID(),
        iconName: String,
        title: String,
        subtitle: String? = nil,
        duration: TimeInterval = 4.0,
        playsSound: Bool = true
    ) {
        self.id = id
        self.iconName = iconName
        self.title = title
        self.subtitle = subtitle
        self.duration = duration
        self.playsSound = playsSound
    }
}

public struct NotchTab: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let iconName: String
    public let widgetIDs: [String]
    public let expandedSize: CGSize

    public init(
        id: String,
        title: String,
        iconName: String,
        widgetIDs: [String],
        expandedSize: CGSize
    ) {
        self.id = id
        self.title = title
        self.iconName = iconName
        self.widgetIDs = widgetIDs
        self.expandedSize = expandedSize
    }
}

public struct NotchConfig: Equatable, Sendable {
    public let expandedSize: CGSize
    public let notificationSize: CGSize
    public let compactRightWidth: CGFloat
    public let compactRightSpacing: CGFloat
    public let hoverOpenDelay: TimeInterval
    public let hoverCloseDelay: TimeInterval

    public static let `default` = NotchConfig()

    public init(
        expandedSize: CGSize = CGSize(width: 340, height: 152),
        notificationSize: CGSize = CGSize(width: 300, height: 84),
        compactRightWidth: CGFloat = 140,
        compactRightSpacing: CGFloat = 8,
        hoverOpenDelay: TimeInterval = 0,
        hoverCloseDelay: TimeInterval = 0
    ) {
        self.expandedSize = expandedSize
        self.notificationSize = notificationSize
        self.compactRightWidth = compactRightWidth
        self.compactRightSpacing = compactRightSpacing
        self.hoverOpenDelay = hoverOpenDelay
        self.hoverCloseDelay = hoverCloseDelay
    }
}
