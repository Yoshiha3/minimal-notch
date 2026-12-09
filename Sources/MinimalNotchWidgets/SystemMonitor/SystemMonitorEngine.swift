import Foundation

public struct CPUTickSample: Equatable, Sendable {
    public let user: UInt64
    public let system: UInt64
    public let idle: UInt64
    public let nice: UInt64

    public init(user: UInt64, system: UInt64, idle: UInt64, nice: UInt64) {
        self.user = user
        self.system = system
        self.idle = idle
        self.nice = nice
    }
}

public struct CPUUsageBreakdown: Equatable, Sendable {
    public let total: Double
    public let user: Double
    public let system: Double

    public static let zero = CPUUsageBreakdown(total: 0, user: 0, system: 0)

    public init(total: Double, user: Double, system: Double) {
        self.total = total
        self.user = user
        self.system = system
    }
}

public struct MemorySample: Equatable, Sendable {
    public let totalBytes: UInt64
    public let usedBytes: UInt64

    public init(totalBytes: UInt64, usedBytes: UInt64) {
        self.totalBytes = totalBytes
        self.usedBytes = usedBytes
    }

    public var usageRatio: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1, max(0, Double(usedBytes) / Double(totalBytes)))
    }
}

public struct GPUSample: Equatable, Sendable {
    public let utilizationPercent: Int?
    public let rendererPercent: Int?
    public let tilerPercent: Int?
    public let inUseMemoryBytes: UInt64?

    public init(
        utilizationPercent: Int?,
        rendererPercent: Int? = nil,
        tilerPercent: Int? = nil,
        inUseMemoryBytes: UInt64? = nil
    ) {
        self.utilizationPercent = utilizationPercent
        self.rendererPercent = rendererPercent
        self.tilerPercent = tilerPercent
        self.inUseMemoryBytes = inUseMemoryBytes
    }
}

public enum BatteryPowerState: Equatable, Sendable {
    case discharging
    case charging
    case charged
    case acAttached
}

public struct BatterySample: Equatable, Sendable {
    public let levelPercent: Int
    public let state: BatteryPowerState
    public let timeToEmptyMinutes: Int?
    public let timeToFullMinutes: Int?

    public init(
        levelPercent: Int,
        state: BatteryPowerState,
        timeToEmptyMinutes: Int? = nil,
        timeToFullMinutes: Int? = nil
    ) {
        self.levelPercent = min(100, max(0, levelPercent))
        self.state = state
        self.timeToEmptyMinutes = timeToEmptyMinutes
        self.timeToFullMinutes = timeToFullMinutes
    }

    public var levelRatio: Double {
        Double(levelPercent) / 100.0
    }
}

public enum MetricSeverity: Equatable, Sendable {
    case normal
    case elevated
    case high
}

public struct SystemMetricsSnapshot: Equatable, Sendable {
    public let cpu: CPUUsageBreakdown
    public let memory: MemorySample
    public let gpuUsage: Double?
    public let gpuInUseMemoryBytes: UInt64?
    public let battery: BatterySample?

    public static let empty = SystemMetricsSnapshot(
        cpu: .zero,
        memory: MemorySample(totalBytes: 0, usedBytes: 0),
        gpuUsage: nil,
        gpuInUseMemoryBytes: nil,
        battery: nil
    )

    public init(
        cpu: CPUUsageBreakdown,
        memory: MemorySample,
        gpuUsage: Double?,
        gpuInUseMemoryBytes: UInt64?,
        battery: BatterySample? = nil
    ) {
        self.cpu = cpu
        self.memory = memory
        self.gpuUsage = gpuUsage
        self.gpuInUseMemoryBytes = gpuInUseMemoryBytes
        self.battery = battery
    }
}

public enum SystemMonitorEngine {
    public static let bytesPerMegabyte: UInt64 = 1_048_576
    public static let bytesPerGigabyte: UInt64 = 1_073_741_824

    public static func cpuUsage(
        previous: CPUTickSample,
        current: CPUTickSample
    ) -> CPUUsageBreakdown {
        let deltaUser = current.user >= previous.user ? current.user - previous.user : 0
        let deltaSystem = current.system >= previous.system ? current.system - previous.system : 0
        let deltaIdle = current.idle >= previous.idle ? current.idle - previous.idle : 0
        let deltaNice = current.nice >= previous.nice ? current.nice - previous.nice : 0

        let deltaTotal = deltaUser + deltaSystem + deltaIdle + deltaNice
        guard deltaTotal > 0 else { return .zero }

        let totalDouble = Double(deltaTotal)
        let userRatio = clampRatio(Double(deltaUser + deltaNice) / totalDouble)
        let systemRatio = clampRatio(Double(deltaSystem) / totalDouble)
        let totalRatio = clampRatio(Double(deltaUser + deltaNice + deltaSystem) / totalDouble)

        return CPUUsageBreakdown(
            total: totalRatio,
            user: userRatio,
            system: systemRatio
        )
    }

    public static func memoryUsedBytes(
        internalPages: UInt64,
        purgeablePages: UInt64,
        wiredPages: UInt64,
        compressedPages: UInt64,
        pageSize: UInt64,
        totalBytes: UInt64
    ) -> UInt64 {
        let appPages = internalPages > purgeablePages ? internalPages - purgeablePages : 0
        let totalUsedPages = appPages
            .addingReportingOverflow(wiredPages).partialValue
            .addingReportingOverflow(compressedPages).partialValue
        let (bytes, overflow) = totalUsedPages.multipliedReportingOverflow(by: pageSize)
        if overflow {
            return totalBytes
        }
        return min(bytes, totalBytes)
    }

    public static func gpuUsageRatio(from sample: GPUSample) -> Double? {
        guard let rawPercent = sample.utilizationPercent ?? sample.rendererPercent ?? sample.tilerPercent else {
            return nil
        }
        return clampRatio(Double(rawPercent) / 100.0)
    }

    public static func severity(for ratio: Double) -> MetricSeverity {
        let clamped = clampRatio(ratio)
        if clamped >= 0.85 {
            return .high
        }
        if clamped >= 0.65 {
            return .elevated
        }
        return .normal
    }

    public static func batteryPercent(currentCapacity: Double, maxCapacity: Double) -> Int {
        guard currentCapacity.isFinite, maxCapacity.isFinite, maxCapacity > 0 else {
            return 0
        }
        let ratio = clampRatio(currentCapacity / maxCapacity)
        return Int((ratio * 100.0).rounded())
    }

    public static func batteryPowerState(
        isCharging: Bool,
        isCharged: Bool,
        isOnAC: Bool,
        levelPercent: Int
    ) -> BatteryPowerState {
        if isCharging {
            return .charging
        }
        if isCharged || (isOnAC && levelPercent >= 100) {
            return .charged
        }
        if isOnAC {
            return .acAttached
        }
        return .discharging
    }

    public static func batterySeverity(for sample: BatterySample) -> MetricSeverity {
        guard sample.state == .discharging else {
            return .normal
        }
        if sample.levelPercent <= 15 {
            return .high
        }
        if sample.levelPercent <= 30 {
            return .elevated
        }
        return .normal
    }

    public static func batteryIconName(for sample: BatterySample?) -> String {
        guard let sample else { return "battery.0percent" }
        switch sample.state {
        case .charging:
            return "bolt.fill"
        case .charged:
            return "battery.100percent"
        case .acAttached:
            return "powerplug.fill"
        case .discharging:
            switch sample.levelPercent {
            case 88...: return "battery.100percent"
            case 63..<88: return "battery.75percent"
            case 38..<63: return "battery.50percent"
            case 13..<38: return "battery.25percent"
            default: return "battery.0percent"
            }
        }
    }

    public static func formatBatteryDuration(minutes: Int) -> String {
        guard minutes > 0 else { return "1分未満" }
        let hours = minutes / 60
        let remainingMinutes = minutes % 60
        if hours > 0 && remainingMinutes > 0 {
            return "\(hours)時間\(remainingMinutes)分"
        }
        if hours > 0 {
            return "\(hours)時間"
        }
        return "\(remainingMinutes)分"
    }

    public static func formatBatterySubtitle(for sample: BatterySample?) -> String {
        guard let sample else { return "取得不可" }
        switch sample.state {
        case .discharging:
            if let minutes = sample.timeToEmptyMinutes, minutes > 0 {
                return "残り \(formatBatteryDuration(minutes: minutes))"
            }
            return "残り 計測中"
        case .charging:
            if let minutes = sample.timeToFullMinutes, minutes > 0 {
                return "充電 あと\(formatBatteryDuration(minutes: minutes))"
            }
            return "充電中"
        case .charged:
            return "フル充電"
        case .acAttached:
            return "電源接続中"
        }
    }

    public static func appendHistory(
        _ history: [Double],
        value: Double,
        maxCount: Int = 24
    ) -> [Double] {
        guard maxCount > 0 else { return [] }
        var next = history
        next.append(clampRatio(value))
        if next.count > maxCount {
            next.removeFirst(next.count - maxCount)
        }
        return next
    }

    public static func formatPercent(_ ratio: Double) -> String {
        let percent = Int((clampRatio(ratio) * 100.0).rounded())
        return "\(percent)%"
    }

    public static func formatMemory(bytes: UInt64) -> String {
        if bytes >= bytesPerGigabyte {
            let gb = Double(bytes) / Double(bytesPerGigabyte)
            return String(format: "%.1f GB", gb)
        }
        let mb = Int((Double(bytes) / Double(bytesPerMegabyte)).rounded())
        return "\(mb) MB"
    }

    public static func formatMemorySummary(usedBytes: UInt64, totalBytes: UInt64) -> String {
        guard totalBytes > 0 else { return "--" }
        let usedGB = Double(usedBytes) / Double(bytesPerGigabyte)
        let totalGB = Double(totalBytes) / Double(bytesPerGigabyte)
        let roundedTotal = totalGB.rounded()
        if abs(totalGB - roundedTotal) < 0.05 {
            return String(format: "%.1f / %.0f GB", usedGB, roundedTotal)
        }
        return String(format: "%.1f / %.1f GB", usedGB, totalGB)
    }

    private static func clampRatio(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(1, max(0, value))
    }
}
