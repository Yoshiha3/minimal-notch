import Foundation
import MinimalNotchCore

public enum PomodoroPhase: Equatable, Sendable {
    case focus
    case breakTime

    public var label: String {
        switch self {
        case .focus: "集中"
        case .breakTime: "休憩"
        }
    }

    public var iconName: String {
        switch self {
        case .focus: "flame.fill"
        case .breakTime: "cup.and.saucer.fill"
        }
    }

    public var toggled: PomodoroPhase {
        switch self {
        case .focus: .breakTime
        case .breakTime: .focus
        }
    }
}

public enum PomodoroRunState: Equatable, Sendable {
    case idle
    case running
    case paused
}

public struct PomodoroConfig: Equatable, Sendable {
    public let focusDuration: Int
    public let breakDuration: Int

    public static let `default` = PomodoroConfig()

    public init(focusDuration: Int = 25 * 60, breakDuration: Int = 5 * 60) {
        self.focusDuration = max(1, focusDuration)
        self.breakDuration = max(1, breakDuration)
    }

    public func duration(for phase: PomodoroPhase) -> Int {
        switch phase {
        case .focus: focusDuration
        case .breakTime: breakDuration
        }
    }
}

public struct PomodoroState: Equatable, Sendable {
    public var phase: PomodoroPhase
    public var runState: PomodoroRunState
    public var remainingSeconds: Int
    public var config: PomodoroConfig

    public init(
        phase: PomodoroPhase = .focus,
        runState: PomodoroRunState = .idle,
        remainingSeconds: Int? = nil,
        config: PomodoroConfig = .default
    ) {
        self.phase = phase
        self.runState = runState
        self.config = config
        self.remainingSeconds = remainingSeconds ?? config.duration(for: phase)
    }
}

public enum PomodoroAction: Equatable, Sendable {
    case start
    case pause
    case toggleStartPause
    case reset
    case switchPhase
    case tick(seconds: Int = 1)
}

public enum PomodoroEvent: Equatable, Sendable {
    case phaseCompleted(completed: PomodoroPhase, next: PomodoroPhase)
}

public enum PomodoroEngine {
    public static func reduce(
        state: PomodoroState,
        action: PomodoroAction
    ) -> (state: PomodoroState, event: PomodoroEvent?) {
        var next = state

        switch action {
        case .start:
            next.runState = .running
            return (next, nil)

        case .pause:
            if state.runState == .running {
                next.runState = .paused
            }
            return (next, nil)

        case .toggleStartPause:
            next.runState = (state.runState == .running) ? .paused : .running
            return (next, nil)

        case .reset:
            next.runState = .idle
            next.remainingSeconds = state.config.duration(for: state.phase)
            return (next, nil)

        case .switchPhase:
            let nextPhase = state.phase.toggled
            next.phase = nextPhase
            next.runState = .idle
            next.remainingSeconds = state.config.duration(for: nextPhase)
            return (next, nil)

        case .tick(let seconds):
            guard state.runState == .running, seconds > 0 else {
                return (next, nil)
            }
            let updatedRemaining = state.remainingSeconds - seconds
            if updatedRemaining <= 0 {
                let nextPhase = state.phase.toggled
                next.phase = nextPhase
                next.remainingSeconds = state.config.duration(for: nextPhase)
                next.runState = .running
                return (next, .phaseCompleted(completed: state.phase, next: nextPhase))
            }
            next.remainingSeconds = updatedRemaining
            return (next, nil)
        }
    }

    public static func formattedTime(seconds: Int) -> String {
        let clamped = max(0, seconds)
        let minutes = clamped / 60
        let secs = clamped % 60
        let minText = minutes < 10 ? "0\(minutes)" : "\(minutes)"
        let secText = secs < 10 ? "0\(secs)" : "\(secs)"
        return "\(minText):\(secText)"
    }

    public static func compactItem(for state: PomodoroState) -> NotchCompactItem? {
        guard state.runState != .idle else { return nil }
        return NotchCompactItem(
            id: "pomodoro",
            iconName: state.phase.iconName,
            text: formattedTime(seconds: state.remainingSeconds),
            isDimmed: state.runState == .paused
        )
    }

    public static func notification(
        for event: PomodoroEvent,
        config: PomodoroConfig = .default
    ) -> NotchNotification {
        switch event {
        case .phaseCompleted(let completed, let next):
            let nextMinutes = max(1, config.duration(for: next) / 60)
            return NotchNotification(
                iconName: next.iconName,
                title: "\(completed.label)終了",
                subtitle: "\(nextMinutes)分の\(next.label)を開始します",
                duration: 4.0,
                playsSound: true
            )
        }
    }
}
