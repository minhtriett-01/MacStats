import Foundation
import IOKit

public final class DiskCollector: @unchecked Sendable {
    private var previousReadBytes: UInt64?
    private var previousWriteBytes: UInt64?
    private var previousTimestamp: Date?

    public init() {}

    public func collect(ssdTempC: Double?) -> DiskSnapshot {
        let volumes = collectVolumes()
        let (readRate, writeRate) = collectThroughput()
        return DiskSnapshot(
            volumes: volumes,
            readBytesPerSec: readRate,
            writeBytesPerSec: writeRate,
            ssdTemperatureC: ssdTempC
        )
    }

    private func collectVolumes() -> [VolumeInfo] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeIsInternalKey,
            .volumeIsBrowsableKey,
            .volumeIsLocalKey
        ]

        guard let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else {
            return []
        }

        var list: [VolumeInfo] = []
        var seen = Set<String>()

        for url in urls {
            guard let vals = try? url.resourceValues(forKeys: Set(keys)),
                  vals.volumeIsLocal == true,
                  let total = vals.volumeTotalCapacity,
                  total > 0 else {
                continue
            }

            let path = url.path
            guard !seen.contains(path) else { continue }
            seen.insert(path)

            let freeRaw = UInt64(max(0, vals.volumeAvailableCapacity ?? 0))
            let freeImportant = UInt64(max(0, vals.volumeAvailableCapacityForImportantUsage ?? Int64(freeRaw)))
            let purgeable = freeImportant > freeRaw ? (freeImportant - freeRaw) : 0
            let name = vals.volumeName ?? url.lastPathComponent
            let isInternal = vals.volumeIsInternal ?? (path == "/")

            list.append(
                VolumeInfo(
                    id: path,
                    name: name.isEmpty ? "Macintosh HD" : name,
                    mountPath: path,
                    totalBytes: UInt64(total),
                    freeBytes: freeRaw,
                    purgeableBytes: purgeable,
                    isInternal: isInternal
                )
            )
        }

        return list.sorted { a, b in
            if a.mountPath == "/" { return true }
            if b.mountPath == "/" { return false }
            return a.isInternal && !b.isInternal
        }
    }

    private func collectThroughput() -> (readRate: Double, writeRate: Double) {
        var totalRead: UInt64 = 0
        var totalWrite: UInt64 = 0

        let matching = IOServiceMatching("IOBlockStorageDriver")
        var iterator: io_iterator_t = IO_OBJECT_NULL
        if IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS {
            defer { IOObjectRelease(iterator) }
            var service = IOIteratorNext(iterator)
            while service != IO_OBJECT_NULL {
                defer {
                    IOObjectRelease(service)
                    service = IOIteratorNext(iterator)
                }

                if let statsRef = IORegistryEntryCreateCFProperty(service, "Statistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? [String: Any] {
                    if let r = statsRef["Bytes (Read)"] as? NSNumber {
                        totalRead &+= r.uint64Value
                    }
                    if let w = statsRef["Bytes (Write)"] as? NSNumber {
                        totalWrite &+= w.uint64Value
                    }
                }
            }
        }

        let now = Date()
        var readRate: Double = 0
        var writeRate: Double = 0
        if let prevR = previousReadBytes,
           let prevW = previousWriteBytes,
           let prevTime = previousTimestamp {
            let dt = now.timeIntervalSince(prevTime)
            if dt > 0.1 {
                let dR = totalRead >= prevR ? (totalRead - prevR) : 0
                let dW = totalWrite >= prevW ? (totalWrite - prevW) : 0
                readRate = Double(dR) / dt
                writeRate = Double(dW) / dt
            }
        }

        previousReadBytes = totalRead
        previousWriteBytes = totalWrite
        previousTimestamp = now
        return (readRate, writeRate)
    }
}
