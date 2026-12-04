import Darwin
import Foundation
import IOKit

public protocol SystemMetricsProviding: Sendable {
    func readCPUTicks() -> CPUTickSample?
    func readMemory() -> MemorySample?
    func readGPU() -> GPUSample?
}

public final class MacOSSystemMetricsProvider: SystemMetricsProviding {
    public init() {}

    public func readCPUTicks() -> CPUTickSample? {
        var loadInfo = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &loadInfo) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPointer in
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, intPointer, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        return CPUTickSample(
            user: UInt64(loadInfo.cpu_ticks.0),
            system: UInt64(loadInfo.cpu_ticks.1),
            idle: UInt64(loadInfo.cpu_ticks.2),
            nice: UInt64(loadInfo.cpu_ticks.3)
        )
    }

    public func readMemory() -> MemorySample? {
        let totalBytes = ProcessInfo.processInfo.physicalMemory
        guard totalBytes > 0 else { return nil }

        var vmInfo = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &vmInfo) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPointer in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPointer, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        var hostPageSize: vm_size_t = 0
        host_page_size(mach_host_self(), &hostPageSize)
        let pageSize = hostPageSize > 0 ? UInt64(hostPageSize) : UInt64(getpagesize())

        let usedBytes = SystemMonitorEngine.memoryUsedBytes(
            internalPages: UInt64(vmInfo.internal_page_count),
            purgeablePages: UInt64(vmInfo.purgeable_count),
            wiredPages: UInt64(vmInfo.wire_count),
            compressedPages: UInt64(vmInfo.compressor_page_count),
            pageSize: pageSize,
            totalBytes: totalBytes
        )

        return MemorySample(totalBytes: totalBytes, usedBytes: usedBytes)
    }

    public func readGPU() -> GPUSample? {
        var iterator: io_iterator_t = 0
        let kr = IOServiceGetMatchingServices(
            kIOMainPortDefault,
            IOServiceMatching("IOAccelerator"),
            &iterator
        )
        guard kr == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }

        var bestSample: GPUSample?
        var bestUtilization = -1

        while true {
            let service = IOIteratorNext(iterator)
            if service == 0 { break }
            defer { IOObjectRelease(service) }

            guard let rawProperty = IORegistryEntryCreateCFProperty(
                service,
                "PerformanceStatistics" as CFString,
                kCFAllocatorDefault,
                0
            )?.takeRetainedValue(),
                let stats = rawProperty as? [String: Any]
            else {
                continue
            }

            let deviceUtil = (stats["Device Utilization %"] as? NSNumber)?.intValue
            let rendererUtil = (stats["Renderer Utilization %"] as? NSNumber)?.intValue
            let tilerUtil = (stats["Tiler Utilization %"] as? NSNumber)?.intValue
            let inUseMemory = (stats["In use system memory"] as? NSNumber)?.uint64Value

            let sample = GPUSample(
                utilizationPercent: deviceUtil,
                rendererPercent: rendererUtil,
                tilerPercent: tilerUtil,
                inUseMemoryBytes: inUseMemory
            )
            let score = deviceUtil ?? rendererUtil ?? tilerUtil ?? -1
            if bestSample == nil || score > bestUtilization {
                bestSample = sample
                bestUtilization = score
            }
        }

        return bestSample
    }
}
