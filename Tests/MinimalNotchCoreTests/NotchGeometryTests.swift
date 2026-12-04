import CoreGraphics
import Foundation
import Testing
@testable import MinimalNotchCore

@Suite("NotchGeometry")
struct NotchGeometryTests {
    // 14インチ MacBook Pro 相当の画面メトリクス
    private let macBookScreen = ScreenMetrics(
        frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
        topSafeAreaInset: 32,
        auxiliaryTopLeftArea: CGRect(x: 0, y: 950, width: 656, height: 32),
        auxiliaryTopRightArea: CGRect(x: 856, y: 950, width: 656, height: 32)
    )

    @Test("物理ノッチ搭載ディスプレイで各矩形が正しく計算される")
    func calculatesLayoutForNotchDisplay() {
        let config = NotchConfig(
            expandedSize: CGSize(width: 340, height: 152),
            notificationSize: CGSize(width: 300, height: 84),
            compactRightWidth: 140,
            compactRightSpacing: 8
        )

        let layout = NotchGeometry.calculate(screen: macBookScreen, config: config)
        #expect(layout != nil)
        guard let layout else { return }

        #expect(layout.notchRect == CGRect(x: 656, y: 950, width: 200, height: 32))
        #expect(layout.compactRightRect == CGRect(x: 864, y: 950, width: 140, height: 32))
        #expect(layout.expandedRect == CGRect(x: 586, y: 830, width: 340, height: 152))
        #expect(layout.notificationRect == CGRect(x: 606, y: 898, width: 300, height: 84))
    }

    @Test("物理ノッチがない外部ディスプレイではnilを返す")
    func returnsNilForNonNotchDisplay() {
        let externalDisplay = ScreenMetrics(
            frame: CGRect(x: 0, y: 0, width: 2560, height: 1440),
            topSafeAreaInset: 0,
            auxiliaryTopLeftArea: nil,
            auxiliaryTopRightArea: nil
        )

        #expect(NotchGeometry.calculate(screen: externalDisplay) == nil)
    }

    @Test("左右補助領域に隙間がない場合はnilを返す")
    func returnsNilWhenNoNotchGap() {
        let invalidScreen = ScreenMetrics(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            topSafeAreaInset: 32,
            auxiliaryTopLeftArea: CGRect(x: 0, y: 950, width: 756, height: 32),
            auxiliaryTopRightArea: CGRect(x: 756, y: 950, width: 756, height: 32)
        )

        #expect(NotchGeometry.calculate(screen: invalidScreen) == nil)
    }

    @Test("hidden/compact時はノッチ領域と画面最上端のホバーのみヒットする")
    func hitTestInRestingModes() {
        let layout = NotchGeometry.calculate(screen: macBookScreen)!

        // ノッチ中央と最上端（y == maxY）
        #expect(NotchGeometry.hitTest(point: CGPoint(x: 756, y: 966), layout: layout, mode: .hidden))
        #expect(NotchGeometry.hitTest(point: CGPoint(x: 756, y: 982), layout: layout, mode: .compact))

        // 展開領域の下部やノッチ右側は非ヒット
        #expect(!NotchGeometry.hitTest(point: CGPoint(x: 756, y: 900), layout: layout, mode: .hidden))
        #expect(!NotchGeometry.hitTest(point: CGPoint(x: 900, y: 966), layout: layout, mode: .compact))
    }

    @Test("expanded時は展開パネル内のカーソルでヒットを維持する")
    func hitTestInExpandedMode() {
        let layout = NotchGeometry.calculate(screen: macBookScreen)!

        #expect(NotchGeometry.hitTest(point: CGPoint(x: 756, y: 850), layout: layout, mode: .expanded))
        #expect(!NotchGeometry.hitTest(point: CGPoint(x: 756, y: 800), layout: layout, mode: .expanded))
    }

    @Test("notifying時は通知領域内のカーソルでヒットする")
    func hitTestInNotifyingMode() {
        let layout = NotchGeometry.calculate(screen: macBookScreen)!
        let notification = NotchNotification(iconName: "timer", title: "完了")

        #expect(NotchGeometry.hitTest(point: CGPoint(x: 756, y: 910), layout: layout, mode: .notifying(notification)))
        #expect(!NotchGeometry.hitTest(point: CGPoint(x: 756, y: 850), layout: layout, mode: .notifying(notification)))
    }

    @Test("expandedSize指定時はタブごとの展開矩形が中央揃えで計算される")
    func calculatesCustomExpandedSize() {
        let layout = NotchGeometry.calculate(
            screen: macBookScreen,
            config: .default,
            expandedSize: CGSize(width: 440, height: 188)
        )
        #expect(layout != nil)
        guard let layout else { return }

        // notchRect.midX = 756, width = 440 -> x = 756 - 220 = 536
        // topY = 982, height = 188 -> y = 982 - 188 = 794
        #expect(layout.expandedRect == CGRect(x: 536, y: 794, width: 440, height: 188))
        #expect(NotchGeometry.hitTest(point: CGPoint(x: 550, y: 810), layout: layout, mode: .expanded))
        #expect(!NotchGeometry.hitTest(point: CGPoint(x: 550, y: 790), layout: layout, mode: .expanded))
    }

    @Test("panelContainerRectは選択タブが変わっても全タブの最大サイズで一定になる")
    func calculatesFixedPanelContainerRectAcrossTabs() {
        let tabSizes = [
            CGSize(width: 340, height: 178),
            CGSize(width: 440, height: 188),
        ]
        let smallTabLayout = NotchGeometry.calculate(
            screen: macBookScreen,
            config: .default,
            expandedSize: tabSizes[0]
        )!
        let largeTabLayout = NotchGeometry.calculate(
            screen: macBookScreen,
            config: .default,
            expandedSize: tabSizes[1]
        )!

        let smallContainer = NotchGeometry.panelContainerRect(
            layout: smallTabLayout,
            candidateSizes: tabSizes
        )
        let largeContainer = NotchGeometry.panelContainerRect(
            layout: largeTabLayout,
            candidateSizes: tabSizes
        )

        let expected = CGRect(x: 536, y: 794, width: 440, height: 188)
        #expect(smallContainer == expected)
        #expect(largeContainer == expected)
    }

    @Test("panelContainerRectは通知矩形やノッチ矩形より小さくならない")
    func panelContainerRectIncludesNotificationAndNotch() {
        let config = NotchConfig(
            expandedSize: CGSize(width: 240, height: 120),
            notificationSize: CGSize(width: 360, height: 90)
        )
        let layout = NotchGeometry.calculate(screen: macBookScreen, config: config)!

        let container = NotchGeometry.panelContainerRect(
            layout: layout,
            candidateSizes: [CGSize(width: 100, height: 20)]
        )

        // 幅は notificationSize(360)、高さは expandedSize(120) を包含する
        #expect(container == CGRect(x: 576, y: 862, width: 360, height: 120))
    }
}
