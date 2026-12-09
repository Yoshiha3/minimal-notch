import Foundation
import Observation

@MainActor
@Observable
public final class AntigravityUsageStore {
    public private(set) var snapshot: AntigravityUsageSnapshot?
    public private(set) var isRefreshing: Bool = false
    public private(set) var lastUpdatedAt: Date?
    public private(set) var errorMessage: String?
    public private(set) var now: Date

    private let provider: any AntigravityUsageProviding
    private let pollInterval: Duration
    private let clockTickInterval: Duration
    private let nowProvider: @Sendable () -> Date

    private var refreshTask: Task<Void, Never>?
    private var pollTask: Task<Void, Never>?
    private var clockTask: Task<Void, Never>?

    public init(
        provider: any AntigravityUsageProviding = CLIAGYUsageProvider(),
        pollInterval: Duration = .seconds(300),
        clockTickInterval: Duration = .seconds(60),
        nowProvider: @escaping @Sendable () -> Date = Date.init,
        autoStart: Bool = true
    ) {
        self.provider = provider
        self.pollInterval = pollInterval
        self.clockTickInterval = clockTickInterval
        self.nowProvider = nowProvider
        self.now = nowProvider()

        if autoStart {
            start()
        }
    }

    public func start() {
        if pollTask == nil {
            refresh()
            pollTask = Task { [weak self] in
                while let self, !Task.isCancelled {
                    do {
                        try await Task.sleep(for: self.pollInterval)
                    } catch {
                        break
                    }
                    guard !Task.isCancelled else { break }
                    await self.refreshNow()
                }
            }
        }

        if clockTask == nil {
            clockTask = Task { [weak self] in
                while let self, !Task.isCancelled {
                    do {
                        try await Task.sleep(for: self.clockTickInterval)
                    } catch {
                        break
                    }
                    guard !Task.isCancelled else { break }
                    self.now = self.nowProvider()
                }
            }
        }
    }

    public func stop() {
        refreshTask?.cancel()
        refreshTask = nil
        pollTask?.cancel()
        pollTask = nil
        clockTask?.cancel()
        clockTask = nil
    }

    public func refresh() {
        guard !isRefreshing else { return }
        refreshTask = Task { [weak self] in
            await self?.refreshNow()
        }
    }

    public func refreshNow() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            let fetched = try await provider.fetchUsage()
            guard !Task.isCancelled else { return }
            let timestamp = nowProvider()
            snapshot = fetched
            lastUpdatedAt = timestamp
            now = timestamp
            errorMessage = nil
        } catch is CancellationError {
            return
        } catch let usageError as AntigravityUsageError {
            guard !Task.isCancelled else { return }
            errorMessage = usageError.userMessage
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = AntigravityUsageError.commandFailed(error.localizedDescription).userMessage
        }
    }
}
