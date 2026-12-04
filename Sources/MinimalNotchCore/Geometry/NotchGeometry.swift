import CoreGraphics
import Foundation

public struct ScreenMetrics: Equatable, Sendable {
    public let frame: CGRect
    public let topSafeAreaInset: CGFloat
    public let auxiliaryTopLeftArea: CGRect?
    public let auxiliaryTopRightArea: CGRect?

    public init(
        frame: CGRect,
        topSafeAreaInset: CGFloat,
        auxiliaryTopLeftArea: CGRect?,
        auxiliaryTopRightArea: CGRect?
    ) {
        self.frame = frame
        self.topSafeAreaInset = topSafeAreaInset
        self.auxiliaryTopLeftArea = auxiliaryTopLeftArea
        self.auxiliaryTopRightArea = auxiliaryTopRightArea
    }
}

public struct NotchLayout: Equatable, Sendable {
    public let notchRect: CGRect
    public let compactRightRect: CGRect
    public let expandedRect: CGRect
    public let notificationRect: CGRect

    public init(
        notchRect: CGRect,
        compactRightRect: CGRect,
        expandedRect: CGRect,
        notificationRect: CGRect
    ) {
        self.notchRect = notchRect
        self.compactRightRect = compactRightRect
        self.expandedRect = expandedRect
        self.notificationRect = notificationRect
    }
}

public enum NotchGeometry {
    public static func calculate(
        screen: ScreenMetrics,
        config: NotchConfig = .default,
        expandedSize: CGSize? = nil
    ) -> NotchLayout? {
        guard screen.topSafeAreaInset > 0,
              let leftArea = screen.auxiliaryTopLeftArea,
              let rightArea = screen.auxiliaryTopRightArea
        else {
            return nil
        }

        let notchWidth = rightArea.minX - leftArea.maxX
        guard notchWidth > 0 else { return nil }

        let notchHeight = screen.topSafeAreaInset
        let topY = screen.frame.maxY

        let notchRect = CGRect(
            x: leftArea.maxX,
            y: topY - notchHeight,
            width: notchWidth,
            height: notchHeight
        )

        let availableRightWidth = max(0, rightArea.width - config.compactRightSpacing)
        let compactWidth = min(config.compactRightWidth, availableRightWidth)
        let compactRightRect = CGRect(
            x: notchRect.maxX + config.compactRightSpacing,
            y: topY - notchHeight,
            width: compactWidth,
            height: notchHeight
        )

        let targetExpandedSize = expandedSize ?? config.expandedSize
        let expandedWidth = max(targetExpandedSize.width, notchWidth)
        let expandedHeight = max(targetExpandedSize.height, notchHeight)
        let expandedRect = CGRect(
            x: notchRect.midX - expandedWidth / 2,
            y: topY - expandedHeight,
            width: expandedWidth,
            height: expandedHeight
        )

        let notificationWidth = max(config.notificationSize.width, notchWidth)
        let notificationHeight = max(config.notificationSize.height, notchHeight)
        let notificationRect = CGRect(
            x: notchRect.midX - notificationWidth / 2,
            y: topY - notificationHeight,
            width: notificationWidth,
            height: notificationHeight
        )

        return NotchLayout(
            notchRect: notchRect,
            compactRightRect: compactRightRect,
            expandedRect: expandedRect,
            notificationRect: notificationRect
        )
    }

    public static func panelContainerRect(
        layout: NotchLayout,
        candidateSizes: [CGSize]
    ) -> CGRect {
        let baseWidth = max(
            layout.notchRect.width,
            layout.expandedRect.width,
            layout.notificationRect.width
        )
        let baseHeight = max(
            layout.notchRect.height,
            layout.expandedRect.height,
            layout.notificationRect.height
        )
        let maxWidth = candidateSizes.reduce(baseWidth) { max($0, $1.width) }
        let maxHeight = candidateSizes.reduce(baseHeight) { max($0, $1.height) }

        return CGRect(
            x: layout.notchRect.midX - maxWidth / 2,
            y: layout.notchRect.maxY - maxHeight,
            width: maxWidth,
            height: maxHeight
        )
    }

    public static func hitTest(
        point: CGPoint,
        layout: NotchLayout,
        mode: NotchMode
    ) -> Bool {
        switch mode {
        case .hidden, .compact:
            return containsInclusive(layout.notchRect, point: point)
        case .expanded:
            return containsInclusive(layout.expandedRect, point: point)
                || containsInclusive(layout.notchRect, point: point)
        case .notifying:
            return containsInclusive(layout.notificationRect, point: point)
                || containsInclusive(layout.notchRect, point: point)
        }
    }

    // 画面最上端（y == maxY）にカーソルを当てた際も確実にホバー判定するため閉区間で評価する
    private static func containsInclusive(_ rect: CGRect, point: CGPoint) -> Bool {
        point.x >= rect.minX && point.x <= rect.maxX
            && point.y >= rect.minY && point.y <= rect.maxY
    }
}
