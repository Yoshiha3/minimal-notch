import Foundation
import Testing
@testable import MinimalNotchWidgets

private final class MockMetricsProvider: SystemMetricsProviding, @unchecked Sendable {
    var cpuSamples: [CPUTickSample]
    var memorySample: MemorySample?
    var gpuSample: GPUSample?
    var batterySample: BatterySample?
    private var index = 0

    init(
        cpuSamples: [CPUTickSample],
        memorySample: MemorySample?,
        gpuSample: GPUSample?,
        batterySample: BatterySample? = nil
    ) {
        self.cpuSamples = cpuSamples
        self.memorySample = memorySample
        self.gpuSample = gpuSample
        self.batterySample = batterySample
    }

    func readCPUTicks() -> CPUTickSample? {
        guard !cpuSamples.isEmpty else { return nil }
        let sample = cpuSamples[min(index, cpuSamples.count - 1)]
        index += 1
        return sample
    }

    func readMemory() -> MemorySample? { memorySample }
    func readGPU() -> GPUSample? { gpuSample }
    func readBattery() -> BatterySample? { batterySample }
}

@Suite("SystemMonitorEngine")
struct SystemMonitorEngineTests {
    @Test("CPUティック差分から合計・User・System使用率を正しく計算する")
    func calculatesCPUUsageFromTickDelta() {
        let prev = CPUTickSample(user: 100, system: 50, idle: 850, nice: 0)
        let curr = CPUTickSample(user: 125, system: 65, idle: 905, nice: 5)
        // delta: user=25, nice=5 -> user+nice=30, system=15, idle=55, total=100

        let usage = SystemMonitorEngine.cpuUsage(previous: prev, current: curr)
        #expect(abs(usage.user - 0.30) < 0.0001)
        #expect(abs(usage.system - 0.15) < 0.0001)
        #expect(abs(usage.total - 0.45) < 0.0001)
    }

    @Test("CPUティック差分が0または逆転時は0を返す")
    func handlesZeroOrRegressedCPUTicks() {
        let sample = CPUTickSample(user: 100, system: 50, idle: 850, nice: 0)
        #expect(SystemMonitorEngine.cpuUsage(previous: sample, current: sample) == .zero)

        let smaller = CPUTickSample(user: 10, system: 10, idle: 10, nice: 0)
        #expect(SystemMonitorEngine.cpuUsage(previous: sample, current: smaller) == .zero)
    }

    @Test("メモリページ数から使用量を算出し境界値を安全にクランプする")
    func calculatesMemoryUsedBytes() {
        let pageSize: UInt64 = 16_384
        let total: UInt64 = 16 * SystemMonitorEngine.bytesPerGigabyte

        // (500_000 - 100_000) + 150_000 + 50_000 = 600_000 pages
        let used = SystemMonitorEngine.memoryUsedBytes(
            internalPages: 500_000,
            purgeablePages: 100_000,
            wiredPages: 150_000,
            compressedPages: 50_000,
            pageSize: pageSize,
            totalBytes: total
        )
        #expect(used == 600_000 * pageSize)

        // purgeable > internal でもアンダーフローしない
        let safeUsed = SystemMonitorEngine.memoryUsedBytes(
            internalPages: 10,
            purgeablePages: 50,
            wiredPages: 20,
            compressedPages: 5,
            pageSize: pageSize,
            totalBytes: total
        )
        #expect(safeUsed == 25 * pageSize)

        // 総容量を超える場合は totalBytes でクランプ
        let clamped = SystemMonitorEngine.memoryUsedBytes(
            internalPages: 5_000_000,
            purgeablePages: 0,
            wiredPages: 0,
            compressedPages: 0,
            pageSize: pageSize,
            totalBytes: total
        )
        #expect(clamped == total)
    }

    @Test("GPU使用率はDeviceを優先し未取得時はRenderer・Tilerへフォールバックする")
    func resolvesGPUUsageWithFallback() {
        let primary = GPUSample(utilizationPercent: 34, rendererPercent: 20, tilerPercent: 10)
        #expect(SystemMonitorEngine.gpuUsageRatio(from: primary) == 0.34)

        let fallbackRenderer = GPUSample(utilizationPercent: nil, rendererPercent: 42, tilerPercent: 10)
        #expect(SystemMonitorEngine.gpuUsageRatio(from: fallbackRenderer) == 0.42)

        let fallbackTiler = GPUSample(utilizationPercent: nil, rendererPercent: nil, tilerPercent: 120)
        #expect(SystemMonitorEngine.gpuUsageRatio(from: fallbackTiler) == 1.0)

        let empty = GPUSample(utilizationPercent: nil, rendererPercent: nil, tilerPercent: nil)
        #expect(SystemMonitorEngine.gpuUsageRatio(from: empty) == nil)
    }

    @Test("履歴バッファは上限件数を維持し値を0..1にクランプする")
    func appendsHistoryWithLimit() {
        var history: [Double] = []
        history = SystemMonitorEngine.appendHistory(history, value: -0.2, maxCount: 3)
        history = SystemMonitorEngine.appendHistory(history, value: 0.4, maxCount: 3)
        history = SystemMonitorEngine.appendHistory(history, value: 0.8, maxCount: 3)
        history = SystemMonitorEngine.appendHistory(history, value: 1.5, maxCount: 3)

        #expect(history == [0.4, 0.8, 1.0])
    }

    @Test("パーセント・メモリ容量・負荷レベルが正しくフォーマット・判定される")
    func formatsMetricsAndSeverity() {
        #expect(SystemMonitorEngine.formatPercent(0.246) == "25%")
        #expect(SystemMonitorEngine.formatMemory(bytes: 461_668_352) == "440 MB")
        #expect(SystemMonitorEngine.formatMemory(bytes: 2_684_354_560) == "2.5 GB")

        let used = UInt64(14.2 * Double(SystemMonitorEngine.bytesPerGigabyte))
        let total = 24 * SystemMonitorEngine.bytesPerGigabyte
        #expect(SystemMonitorEngine.formatMemorySummary(usedBytes: used, totalBytes: total) == "14.2 / 24 GB")

        #expect(SystemMonitorEngine.severity(for: 0.40) == .normal)
        #expect(SystemMonitorEngine.severity(for: 0.70) == .elevated)
        #expect(SystemMonitorEngine.severity(for: 0.90) == .high)
    }

    @Test("バッテリー残量・状態・重要度・残り時間フォーマットを正しく判定する")
    func evaluatesBatteryMetricsAndFormatting() {
        #expect(SystemMonitorEngine.batteryPercent(currentCapacity: 74, maxCapacity: 100) == 74)
        #expect(SystemMonitorEngine.batteryPercent(currentCapacity: 120, maxCapacity: 100) == 100)
        #expect(SystemMonitorEngine.batteryPercent(currentCapacity: 50, maxCapacity: 0) == 0)

        #expect(
            SystemMonitorEngine.batteryPowerState(isCharging: true, isCharged: false, isOnAC: true, levelPercent: 60)
                == .charging
        )
        #expect(
            SystemMonitorEngine.batteryPowerState(isCharging: false, isCharged: true, isOnAC: true, levelPercent: 100)
                == .charged
        )
        #expect(
            SystemMonitorEngine.batteryPowerState(isCharging: false, isCharged: false, isOnAC: true, levelPercent: 80)
                == .acAttached
        )
        #expect(
            SystemMonitorEngine.batteryPowerState(isCharging: false, isCharged: false, isOnAC: false, levelPercent: 50)
                == .discharging
        )

        #expect(SystemMonitorEngine.formatBatteryDuration(minutes: 260) == "4時間20分")
        #expect(SystemMonitorEngine.formatBatteryDuration(minutes: 180) == "3時間")
        #expect(SystemMonitorEngine.formatBatteryDuration(minutes: 45) == "45分")
        #expect(SystemMonitorEngine.formatBatteryDuration(minutes: 0) == "1分未満")

        let dischargingKnown = BatterySample(levelPercent: 68, state: .discharging, timeToEmptyMinutes: 260)
        #expect(SystemMonitorEngine.formatBatterySubtitle(for: dischargingKnown) == "残り 4時間20分")
        #expect(SystemMonitorEngine.batterySeverity(for: dischargingKnown) == .normal)
        #expect(SystemMonitorEngine.batteryIconName(for: dischargingKnown) == "battery.75percent")

        let dischargingLow = BatterySample(levelPercent: 25, state: .discharging, timeToEmptyMinutes: nil)
        #expect(SystemMonitorEngine.formatBatterySubtitle(for: dischargingLow) == "残り 計測中")
        #expect(SystemMonitorEngine.batterySeverity(for: dischargingLow) == .elevated)

        let dischargingCritical = BatterySample(levelPercent: 10, state: .discharging, timeToEmptyMinutes: 25)
        #expect(SystemMonitorEngine.batterySeverity(for: dischargingCritical) == .high)

        let chargingLow = BatterySample(levelPercent: 10, state: .charging, timeToFullMinutes: 95)
        #expect(SystemMonitorEngine.batterySeverity(for: chargingLow) == .normal)
        #expect(SystemMonitorEngine.formatBatterySubtitle(for: chargingLow) == "充電 あと1時間35分")
        #expect(SystemMonitorEngine.batteryIconName(for: chargingLow) == "bolt.fill")

        let charged = BatterySample(levelPercent: 100, state: .charged)
        #expect(SystemMonitorEngine.formatBatterySubtitle(for: charged) == "フル充電")

        let acAttached = BatterySample(levelPercent: 80, state: .acAttached)
        #expect(SystemMonitorEngine.formatBatterySubtitle(for: acAttached) == "電源接続中")
        #expect(SystemMonitorEngine.batteryIconName(for: acAttached) == "powerplug.fill")

        #expect(SystemMonitorEngine.formatBatterySubtitle(for: nil) == "取得不可")
    }

    @Test("SystemMonitorStoreはモックプロバイダから差分CPU・メモリ・GPU・バッテリーと履歴を更新する")
    @MainActor
    func storeUpdatesMetricsAndHistory() {
        let total = 16 * SystemMonitorEngine.bytesPerGigabyte
        let battery = BatterySample(levelPercent: 82, state: .discharging, timeToEmptyMinutes: 315)
        let provider = MockMetricsProvider(
            cpuSamples: [
                CPUTickSample(user: 100, system: 50, idle: 850, nice: 0),
                CPUTickSample(user: 140, system: 60, idle: 900, nice: 0),
            ],
            memorySample: MemorySample(totalBytes: total, usedBytes: total / 2),
            gpuSample: GPUSample(utilizationPercent: 28, inUseMemoryBytes: 512 * SystemMonitorEngine.bytesPerMegabyte),
            batterySample: battery
        )

        let store = SystemMonitorStore(provider: provider, historyLimit: 10, autoStart: false)
        store.sampleOnce()
        #expect(store.snapshot.cpu == .zero)
        #expect(abs(store.snapshot.memory.usageRatio - 0.5) < 0.0001)
        #expect(store.snapshot.gpuUsage == 0.28)
        #expect(store.gpuHistory == [0.28])
        #expect(store.snapshot.battery == battery)

        store.sampleOnce()
        #expect(abs(store.snapshot.cpu.total - 0.5) < 0.0001)
        #expect(store.cpuHistory.count == 2)
    }
}
