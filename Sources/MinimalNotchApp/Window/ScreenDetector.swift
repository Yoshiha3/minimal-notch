import AppKit
import MinimalNotchCore

@MainActor
enum ScreenDetector {
    static func detectNotchLayout(config: NotchConfig = .default) -> NotchLayout? {
        for screen in NSScreen.screens {
            let metrics = ScreenMetrics(
                frame: screen.frame,
                topSafeAreaInset: screen.safeAreaInsets.top,
                auxiliaryTopLeftArea: screen.auxiliaryTopLeftArea,
                auxiliaryTopRightArea: screen.auxiliaryTopRightArea
            )
            if let layout = NotchGeometry.calculate(screen: metrics, config: config) {
                return layout
            }
        }
        return nil
    }
}
