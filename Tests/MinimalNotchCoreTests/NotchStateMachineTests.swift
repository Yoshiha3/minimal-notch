import Foundation
import Testing
@testable import MinimalNotchCore

@Suite("NotchStateMachine")
struct NotchStateMachineTests {
    private let sampleItem = NotchCompactItem(id: "pomodoro", iconName: "timer", text: "24:59")

    @Test("待機状態からのホバー展開と離脱でhiddenに戻る")
    func hoverFromHiddenAndLeave() {
        let (expanded, effects1) = NotchStateMachine.reduce(
            state: NotchState(),
            event: .hoverChanged(true)
        )
        #expect(expanded.mode == .expanded)
        #expect(expanded.isHovering == true)
        #expect(effects1.isEmpty)

        let (closed, effects2) = NotchStateMachine.reduce(
            state: expanded,
            event: .hoverChanged(false)
        )
        #expect(closed.mode == .hidden)
        #expect(closed.isHovering == false)
        #expect(effects2.isEmpty)
    }

    @Test("コンパクト表示アイテムの有無でhiddenとcompactが切り替わる")
    func compactItemTogglesHiddenAndCompact() {
        let (compact, _) = NotchStateMachine.reduce(
            state: NotchState(),
            event: .compactItemsChanged([sampleItem])
        )
        #expect(compact.mode == .compact)
        #expect(compact.compactItems == [sampleItem])

        let (hidden, _) = NotchStateMachine.reduce(
            state: compact,
            event: .compactItemsChanged([])
        )
        #expect(hidden.mode == .hidden)
        #expect(hidden.compactItems.isEmpty)
    }

    @Test("コンパクト表示中にホバー展開し離脱するとcompactに戻る")
    func hoverFromCompactReturnsToCompact() {
        let initial = NotchState(mode: .compact, isHovering: false, compactItems: [sampleItem])
        let (expanded, _) = NotchStateMachine.reduce(state: initial, event: .hoverChanged(true))
        #expect(expanded.mode == .expanded)

        let (returned, _) = NotchStateMachine.reduce(state: expanded, event: .hoverChanged(false))
        #expect(returned.mode == .compact)
    }

    @Test("非展開時に通知を受け取るとnotifyingへ遷移しタイマーと効果音を要求する")
    func notificationEntersNotifyingAndExpires() {
        let notification = NotchNotification(
            id: UUID(),
            iconName: "cup.and.saucer.fill",
            title: "集中終了",
            subtitle: "休憩を開始します",
            duration: 4.0,
            playsSound: true
        )
        let initial = NotchState(mode: .compact, isHovering: false, compactItems: [sampleItem])

        let (notifying, effects) = NotchStateMachine.reduce(
            state: initial,
            event: .notificationReceived(notification)
        )
        #expect(notifying.mode == .notifying(notification))
        #expect(effects == [
            .playNotificationSound,
            .scheduleNotificationDismiss(id: notification.id, after: 4.0),
        ])

        // 別のIDの期限切れは無視される
        let (stillNotifying, _) = NotchStateMachine.reduce(
            state: notifying,
            event: .notificationExpired(UUID())
        )
        #expect(stillNotifying.mode == .notifying(notification))

        // 該当IDの期限切れでcompactに戻る
        let (afterExpire, _) = NotchStateMachine.reduce(
            state: notifying,
            event: .notificationExpired(notification.id)
        )
        #expect(afterExpire.mode == .compact)
    }

    @Test("通知表示中にホバーすると自動終了をキャンセルしてexpandedへ遷移する")
    func hoveringDuringNotificationExpandsAndCancelsDismiss() {
        let notification = NotchNotification(iconName: "timer", title: "完了")
        let initial = NotchState(mode: .notifying(notification), isHovering: false, compactItems: [sampleItem])

        let (expanded, effects) = NotchStateMachine.reduce(state: initial, event: .hoverChanged(true))
        #expect(expanded.mode == .expanded)
        #expect(effects == [.cancelNotificationDismiss])
    }

    @Test("既にexpanded中に通知を受け取っても縮小せず効果音のみ鳴らす")
    func notificationWhileExpandedKeepsExpanded() {
        let notification = NotchNotification(iconName: "timer", title: "完了", playsSound: true)
        let initial = NotchState(mode: .expanded, isHovering: true, compactItems: [sampleItem])

        let (next, effects) = NotchStateMachine.reduce(state: initial, event: .notificationReceived(notification))
        #expect(next.mode == .expanded)
        #expect(effects == [.playNotificationSound])
    }
}
