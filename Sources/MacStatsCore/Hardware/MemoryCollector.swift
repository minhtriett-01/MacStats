import Foundation
import Darwin

public final class MemoryCollector: @unchecked Sendable {
    public init() {}

    public func collect(processes: [ProcessMetric]) -> MemorySnapshot {
        let totalBytes = ProcessInfo.processInfo.physicalMemory

        var pageSize: vm_size_t = 0
        if host_page_size(mach_host_self(), &pageSize) != KERN_SUCCESS || pageSize == 0 {
            #if arch(arm64)
            pageSize = 16384
            #else
            pageSize = 4096
            #endif
        }

        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let kr = withUnsafeMutablePointer(to: &vmStats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }

        var appBytes: UInt64 = 0
        var wiredBytes: UInt64 = 0
        var compressedBytes: UInt64 = 0
        var cachedBytes: UInt64 = 0
        var freeBytes: UInt64 = 0

        if kr == KERN_SUCCESS {
            let ps = UInt64(pageSize)
            let internalPages = UInt64(vmStats.internal_page_count)
            let purgeablePages = UInt64(vmStats.purgeable_count)
            let appPages = internalPages > purgeablePages ? (internalPages - purgeablePages) : 0

            appBytes = appPages * ps
            wiredBytes = UInt64(vmStats.wire_count) * ps
            compressedBytes = UInt64(vmStats.compressor_page_count) * ps
            cachedBytes = (UInt64(vmStats.external_page_count) + purgeablePages) * ps

            let used = appBytes + wiredBytes + compressedBytes
            freeBytes = totalBytes > used ? (totalBytes - used) : 0
        }

        // Swap usage
        var swap = xsw_usage()
        var swapSize = MemoryLayout<xsw_usage>.size
        var swapUsed: UInt64 = 0
        var swapTotal: UInt64 = 0
        if sysctlbyname("vm.swapusage", &swap, &swapSize, nil, 0) == 0 {
            swapUsed = swap.xsu_used
            swapTotal = swap.xsu_total
        }

        // VM Memory Pressure level
        var pressureRaw: Int32 = 1
        var pressureSize = MemoryLayout<Int32>.size
        let pressure: MemoryPressureLevel
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &pressureRaw, &pressureSize, nil, 0) == 0 {
            switch pressureRaw {
            case 2: pressure = .warning
            case 4: pressure = .critical
            default: pressure = .normal
            }
        } else {
            let pct = totalBytes > 0 ? Double(appBytes + wiredBytes + compressedBytes) / Double(totalBytes) * 100.0 : 0
            pressure = pct >= 90 ? .critical : (pct >= 75 ? .warning : .normal)
        }

        let topMem = Array(processes.sorted { $0.memoryBytes > $1.memoryBytes }.prefix(6))

        return MemorySnapshot(
            totalBytes: totalBytes,
            appBytes: appBytes,
            wiredBytes: wiredBytes,
            compressedBytes: compressedBytes,
            cachedBytes: cachedBytes,
            freeBytes: freeBytes,
            swapUsedBytes: swapUsed,
            swapTotalBytes: swapTotal,
            pressure: pressure,
            topProcesses: CPUCollector.resolvePaths(for: topMem)
        )
    }
}
