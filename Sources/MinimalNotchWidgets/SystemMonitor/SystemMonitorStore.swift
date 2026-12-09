import Foundation
import Observation

@MainActor
@Observable
public final class SystemMonitorStore {
    public private(set) var snapshot: SystemMetricsSnapshot = .empty
    public private(set) var cpuHistory: [Double] = []
    public private(set) var memoryHistory: [Double] = []
    public private(set) var gpuHistory: [Double] = []

    private let provider: any SystemMetricsProviding
    private let pollInterval: Duration
    private let historyLimit: Int
    private var previousCPUTicks: CPUTickSample?
    private var pollTask: Task<Void, Never>?

    public init(
        provider: any SystemMetricsProviding = MacOSSystemMetricsProvider(),
        pollInterval: Duration = .milliseconds(1500),
        historyLimit: Int = 24,
        autoStart: Bool = true
    ) {
        self.provider = provider
        self.pollInterval = pollInterval
        self.historyLimit = historyLimit

        if autoStart {
            start()
        }
    }

    public func start() {
        guard pollTask == nil else { return }
        sampleOnce()
        pollTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                do {
                    try await Task.sleep(for: self.pollInterval)
                } catch {
                    break
                }
                guard !Task.isCancelled else { break }
                self.sampleOnce()
            }
        }
    }

    public func stop() {
        pollTask?.cancel()
        pollTask = nil
    }

    public func sampleOnce() {
        let currentTicks = provider.readCPUTicks()
        let cpuBreakdown: CPUUsageBreakdown
        if let previous = previousCPUTicks, let current = currentTicks {
            cpuBreakdown = SystemMonitorEngine.cpuUsage(previous: previous, current: current)
        } else {
            cpuBreakdown = snapshot.cpu
        }
        if let currentTicks {
            previousCPUTicks = currentTicks
        }

        let memorySample = provider.readMemory() ?? snapshot.memory
        let gpuSample = provider.readGPU()
        let gpuUsage = gpuSample.flatMap { SystemMonitorEngine.gpuUsageRatio(from: $0) }
        let gpuInUseMemory = gpuSample?.inUseMemoryBytes
        let batterySample = provider.readBattery()

        snapshot = SystemMetricsSnapshot(
            cpu: cpuBreakdown,
            memory: memorySample,
            gpuUsage: gpuUsage,
            gpuInUseMemoryBytes: gpuInUseMemory,
            battery: batterySample
        )

        cpuHistory = SystemMonitorEngine.appendHistory(
            cpuHistory,
            value: cpuBreakdown.total,
            maxCount: historyLimit
        )
        memoryHistory = SystemMonitorEngine.appendHistory(
            memoryHistory,
            value: memorySample.usageRatio,
            maxCount: historyLimit
        )
        if let gpuUsage {
            gpuHistory = SystemMonitorEngine.appendHistory(
                gpuHistory,
                value: gpuUsage,
                maxCount: historyLimit
            )
        }
    }
}
