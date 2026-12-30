import Foundation
import IOKit
import Metal

public final class GPUCollector: @unchecked Sendable {
    private let metalDeviceName: String

    public init() {
        self.metalDeviceName = MTLCreateSystemDefaultDevice()?.name ?? "GPU"
    }

    public func collect(gpuTempC: Double?) -> GPUSnapshot {
        var name = metalDeviceName
        var coreCount: Int?
        var deviceUtil: Double = 0
        var rendererUtil: Double = 0
        var tilerUtil: Double = 0
        var memUsed: UInt64 = 0
        var memAlloc: UInt64 = 0

        let matching = IOServiceMatching("IOAccelerator")
        var iterator: io_iterator_t = IO_OBJECT_NULL
        if IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS {
            defer { IOObjectRelease(iterator) }
            var service = IOIteratorNext(iterator)
            while service != IO_OBJECT_NULL {
                defer {
                    IOObjectRelease(service)
                    service = IOIteratorNext(iterator)
                }

                var propsRef: Unmanaged<CFMutableDictionary>?
                guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                      let dict = propsRef?.takeRetainedValue() as? [String: Any] else {
                    continue
                }

                if let model = dict["model"] as? String, !model.isEmpty {
                    name = model
                }
                if let cores = dict["gpu-core-count"] as? NSNumber {
                    coreCount = cores.intValue
                }

                if let perf = dict["PerformanceStatistics"] as? [String: Any] {
                    let dev = number(perf["Device Utilization %"]) ?? number(perf["GPU Activity(%)"]) ?? 0
                    let ren = number(perf["Renderer Utilization %"]) ?? 0
                    let til = number(perf["Tiler Utilization %"]) ?? 0
                    let inUse = uint64(perf["In use system memory"]) ?? uint64(perf["vramUsedBytes"]) ?? 0
                    let alloc = uint64(perf["Alloc system memory"]) ?? uint64(perf["Allocated PB Size"]) ?? 0

                    if dev >= deviceUtil {
                        deviceUtil = min(100, max(0, dev))
                        rendererUtil = min(100, max(0, ren))
                        tilerUtil = min(100, max(0, til))
                        memUsed = inUse
                        memAlloc = alloc
                    }
                }
            }
        }

        return GPUSnapshot(
            name: name,
            coreCount: coreCount,
            deviceUtilization: deviceUtil,
            rendererUtilization: rendererUtil,
            tilerUtilization: tilerUtil,
            memoryUsedBytes: memUsed,
            memoryAllocatedBytes: memAlloc,
            temperatureC: gpuTempC
        )
    }

    private func number(_ value: Any?) -> Double? {
        if let n = value as? NSNumber {
            return n.doubleValue
        }
        return nil
    }

    private func uint64(_ value: Any?) -> UInt64? {
        if let n = value as? NSNumber {
            return n.uint64Value
        }
        return nil
    }
}
