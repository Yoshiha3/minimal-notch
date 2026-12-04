import Foundation
import MinimalNotchCore
import Observation

@MainActor
@Observable
public final class PomodoroStore {
    public private(set) var state: PomodoroState
    public var onCompactItemChanged: ((NotchCompactItem?) -> Void)?
    public var onNotification: ((NotchNotification) -> Void)?

    private var tickTask: Task<Void, Never>?
    private var lastCompactItem: NotchCompactItem?

    public init(config: PomodoroConfig = .default) {
        self.state = PomodoroState(config: config)
    }

    public var compactItem: NotchCompactItem? {
        PomodoroEngine.compactItem(for: state)
    }

    public var formattedTime: String {
        PomodoroEngine.formattedTime(seconds: state.remainingSeconds)
    }

    public func send(_ action: PomodoroAction) {
        let (nextState, event) = PomodoroEngine.reduce(state: state, action: action)
        state = nextState
        syncTimer()

        let currentCompact = PomodoroEngine.compactItem(for: state)
        if currentCompact != lastCompactItem {
            lastCompactItem = currentCompact
            onCompactItemChanged?(currentCompact)
        }

        if let event {
            let notification = PomodoroEngine.notification(for: event, config: state.config)
            onNotification?(notification)
        }
    }

    public func stop() {
        tickTask?.cancel()
        tickTask = nil
    }

    private func syncTimer() {
        if state.runState == .running {
            guard tickTask == nil else { return }
            tickTask = Task { [weak self] in
                while !Task.isCancelled {
                    do {
                        try await Task.sleep(for: .seconds(1))
                    } catch {
                        break
                    }
                    guard !Task.isCancelled else { break }
                    self?.send(.tick(seconds: 1))
                }
            }
        } else {
            tickTask?.cancel()
            tickTask = nil
        }
    }
}
