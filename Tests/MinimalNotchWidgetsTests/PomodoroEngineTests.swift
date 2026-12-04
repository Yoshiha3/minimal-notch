import Foundation
import Testing
@testable import MinimalNotchCore
@testable import MinimalNotchWidgets

@Suite("PomodoroEngine")
struct PomodoroEngineTests {
    @Test("初期状態は集中25分・待機状態である")
    func defaultInitialState() {
        let state = PomodoroState()
        #expect(state.phase == .focus)
        #expect(state.runState == .idle)
        #expect(state.remainingSeconds == 25 * 60)
    }

    @Test("開始・一時停止・リセットが正しく動作する")
    func startPauseAndReset() {
        let initial = PomodoroState()

        let (started, _) = PomodoroEngine.reduce(state: initial, action: .start)
        #expect(started.runState == .running)

        let (ticked, event) = PomodoroEngine.reduce(state: started, action: .tick(seconds: 10))
        #expect(ticked.remainingSeconds == 25 * 60 - 10)
        #expect(event == nil)

        let (paused, _) = PomodoroEngine.reduce(state: ticked, action: .pause)
        #expect(paused.runState == .paused)

        // 一時停止中のtickは無視される
        let (stillPaused, _) = PomodoroEngine.reduce(state: paused, action: .tick(seconds: 5))
        #expect(stillPaused.remainingSeconds == 25 * 60 - 10)

        let (reset, _) = PomodoroEngine.reduce(state: stillPaused, action: .reset)
        #expect(reset.runState == .idle)
        #expect(reset.remainingSeconds == 25 * 60)
    }

    @Test("集中フェーズ完了時に自動で休憩フェーズへ移行し連続稼働する")
    func autoTransitionsFromFocusToBreak() {
        let config = PomodoroConfig(focusDuration: 10, breakDuration: 5)
        let runningFocus = PomodoroState(phase: .focus, runState: .running, remainingSeconds: 1, config: config)

        let (next, event) = PomodoroEngine.reduce(state: runningFocus, action: .tick(seconds: 1))
        #expect(next.phase == .breakTime)
        #expect(next.runState == .running)
        #expect(next.remainingSeconds == 5)
        #expect(event == .phaseCompleted(completed: .focus, next: .breakTime))
    }

    @Test("休憩フェーズ完了時に自動で集中フェーズへ移行し連続稼働する")
    func autoTransitionsFromBreakToFocus() {
        let config = PomodoroConfig(focusDuration: 10, breakDuration: 5)
        let runningBreak = PomodoroState(phase: .breakTime, runState: .running, remainingSeconds: 1, config: config)

        let (next, event) = PomodoroEngine.reduce(state: runningBreak, action: .tick(seconds: 1))
        #expect(next.phase == .focus)
        #expect(next.runState == .running)
        #expect(next.remainingSeconds == 10)
        #expect(event == .phaseCompleted(completed: .breakTime, next: .focus))
    }

    @Test("手動フェーズ切替で反対フェーズの初期時間・待機状態になる")
    func manualPhaseSwitch() {
        let runningFocus = PomodoroState(phase: .focus, runState: .running, remainingSeconds: 120)

        let (switchedToBreak, _) = PomodoroEngine.reduce(state: runningFocus, action: .switchPhase)
        #expect(switchedToBreak.phase == .breakTime)
        #expect(switchedToBreak.runState == .idle)
        #expect(switchedToBreak.remainingSeconds == 5 * 60)

        let (switchedToFocus, _) = PomodoroEngine.reduce(state: switchedToBreak, action: .switchPhase)
        #expect(switchedToFocus.phase == .focus)
        #expect(switchedToFocus.runState == .idle)
        #expect(switchedToFocus.remainingSeconds == 25 * 60)
    }

    @Test("秒数からMM:SS形式へ正しくフォーマットされる")
    func formatsSecondsAsMMSS() {
        #expect(PomodoroEngine.formattedTime(seconds: 1500) == "25:00")
        #expect(PomodoroEngine.formattedTime(seconds: 65) == "01:05")
        #expect(PomodoroEngine.formattedTime(seconds: 0) == "00:00")
        #expect(PomodoroEngine.formattedTime(seconds: -5) == "00:00")
    }

    @Test("コンパクト表示はidle時nil、running/paused時のみ値を返す")
    func compactItemVisibilityAndStyle() {
        let idle = PomodoroState(phase: .focus, runState: .idle, remainingSeconds: 1500)
        #expect(PomodoroEngine.compactItem(for: idle) == nil)

        let running = PomodoroState(phase: .focus, runState: .running, remainingSeconds: 1499)
        let runningItem = PomodoroEngine.compactItem(for: running)
        #expect(runningItem == NotchCompactItem(id: "pomodoro", iconName: "flame.fill", text: "24:59", isDimmed: false))

        let paused = PomodoroState(phase: .breakTime, runState: .paused, remainingSeconds: 180)
        let pausedItem = PomodoroEngine.compactItem(for: paused)
        #expect(pausedItem == NotchCompactItem(id: "pomodoro", iconName: "cup.and.saucer.fill", text: "03:00", isDimmed: true))
    }

    @Test("フェーズ完了イベントからノッチ通知モデルが生成される")
    func buildsNotificationFromPhaseCompletion() {
        let notification = PomodoroEngine.notification(
            for: .phaseCompleted(completed: .focus, next: .breakTime),
            config: .default
        )
        #expect(notification.title == "集中終了")
        #expect(notification.subtitle == "5分の休憩を開始します")
        #expect(notification.iconName == "cup.and.saucer.fill")
        #expect(notification.playsSound == true)
    }

    @Test("待機中の時間変更は現在フェーズの残り時間に即時反映される")
    func adjustDurationInIdleState() {
        let initial = PomodoroState()

        let (focusUpdated, _) = PomodoroEngine.reduce(
            state: initial,
            action: .adjustDuration(phase: .focus, deltaMinutes: 5)
        )
        #expect(focusUpdated.config.focusDuration == 30 * 60)
        #expect(focusUpdated.remainingSeconds == 30 * 60)

        // 別フェーズの変更は現在の残り時間を変えず、切替時に反映される
        let (breakUpdated, _) = PomodoroEngine.reduce(
            state: focusUpdated,
            action: .adjustDuration(phase: .breakTime, deltaMinutes: 1)
        )
        #expect(breakUpdated.config.breakDuration == 6 * 60)
        #expect(breakUpdated.remainingSeconds == 30 * 60)

        let (switched, _) = PomodoroEngine.reduce(state: breakUpdated, action: .switchPhase)
        #expect(switched.phase == .breakTime)
        #expect(switched.remainingSeconds == 6 * 60)
    }

    @Test("時間調整は集中5〜90分・休憩1〜30分の範囲にクランプされる")
    func adjustDurationClampsWithinAllowedRange() {
        let minConfig = PomodoroConfig(focusDuration: 5 * 60, breakDuration: 1 * 60)
        #expect(minConfig.canAdjust(phase: .focus, deltaMinutes: -5) == false)
        #expect(minConfig.adjusted(phase: .focus, deltaMinutes: -5).focusDuration == 5 * 60)
        #expect(minConfig.canAdjust(phase: .breakTime, deltaMinutes: -1) == false)
        #expect(minConfig.adjusted(phase: .breakTime, deltaMinutes: -1).breakDuration == 1 * 60)

        let maxConfig = PomodoroConfig(focusDuration: 90 * 60, breakDuration: 30 * 60)
        #expect(maxConfig.canAdjust(phase: .focus, deltaMinutes: 5) == false)
        #expect(maxConfig.adjusted(phase: .focus, deltaMinutes: 5).focusDuration == 90 * 60)
        #expect(maxConfig.canAdjust(phase: .breakTime, deltaMinutes: 1) == false)
        #expect(maxConfig.adjusted(phase: .breakTime, deltaMinutes: 1).breakDuration == 30 * 60)
    }

    @Test("稼働中・一時停止中の時間変更は進行中の残り時間を維持し次回から反映される")
    func adjustDurationWhileRunningOrPausedPreservesRemainingSeconds() {
        let running = PomodoroState(phase: .focus, runState: .running, remainingSeconds: 120)
        let (adjustedRunning, _) = PomodoroEngine.reduce(
            state: running,
            action: .adjustDuration(phase: .focus, deltaMinutes: 5)
        )
        #expect(adjustedRunning.config.focusDuration == 30 * 60)
        #expect(adjustedRunning.remainingSeconds == 120)

        let (reset, _) = PomodoroEngine.reduce(state: adjustedRunning, action: .reset)
        #expect(reset.remainingSeconds == 30 * 60)

        let paused = PomodoroState(phase: .focus, runState: .paused, remainingSeconds: 1)
        let (adjustedPaused, _) = PomodoroEngine.reduce(
            state: paused,
            action: .adjustDuration(phase: .breakTime, deltaMinutes: 3)
        )
        #expect(adjustedPaused.config.breakDuration == 8 * 60)
        #expect(adjustedPaused.remainingSeconds == 1)

        let (resumed, _) = PomodoroEngine.reduce(state: adjustedPaused, action: .start)
        let (completed, event) = PomodoroEngine.reduce(state: resumed, action: .tick(seconds: 1))
        #expect(completed.phase == .breakTime)
        #expect(completed.remainingSeconds == 8 * 60)
        #expect(event == .phaseCompleted(completed: .focus, next: .breakTime))
    }

    @Test("設定のバリデーションとUserDefaultsへの保存・復元が正しく動作する")
    func configValidationAndPersistence() {
        #expect(PomodoroConfig.validated(focusMinutes: nil, breakMinutes: nil) == .default)
        #expect(PomodoroConfig.validated(focusMinutes: 0, breakMinutes: 99) == .default)
        #expect(PomodoroConfig.validated(focusMinutes: 50, breakMinutes: 10) == PomodoroConfig(focusDuration: 50 * 60, breakDuration: 10 * 60))

        let suiteName = "PomodoroConfigTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        #expect(PomodoroConfig.load(from: defaults) == .default)

        let custom = PomodoroConfig(focusDuration: 45 * 60, breakDuration: 10 * 60)
        custom.save(to: defaults)
        #expect(PomodoroConfig.load(from: defaults) == custom)
    }

    @Test("PomodoroStoreは設定が変化したときのみonConfigChangedを呼ぶ")
    @MainActor
    func storeNotifiesOnlyWhenConfigChanges() {
        var savedConfigs: [PomodoroConfig] = []
        let store = PomodoroStore(
            config: PomodoroConfig(focusDuration: 5 * 60, breakDuration: 5 * 60),
            onConfigChanged: { savedConfigs.append($0) }
        )

        store.send(.adjustDuration(phase: .focus, deltaMinutes: -5))
        #expect(savedConfigs.isEmpty)

        store.send(.adjustDuration(phase: .focus, deltaMinutes: 5))
        #expect(savedConfigs == [PomodoroConfig(focusDuration: 10 * 60, breakDuration: 5 * 60)])
    }
}
