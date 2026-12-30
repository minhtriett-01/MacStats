import Foundation
import IOKit

/// Which logical CPUs are efficiency cores, by the ids `host_processor_info` uses.
/// The order differs between chips (M1 lists its E cores first, Ultra repeats E and P on each die),
/// so each CPU goes by the cluster type in its own device tree node, never by its position.
public struct CoreTopology: Sendable {
    /// Read once, because the layout cannot change while the Mac is running.
    public static let current: CoreTopology = {
        #if arch(arm64)
        let isAppleSilicon = true
        #else
        let isAppleSilicon = false
        #endif
        return CoreTopology(cpuNodes: readCPUNodes(), isAppleSilicon: isAppleSilicon)
    }()

    private let efficiencyFlags: [Bool]
    private let isAppleSilicon: Bool

    /// `cpuNodes` holds the properties of each CPU node, as the I/O Registry returns them.
    public init(cpuNodes: [[String: Any]], isAppleSilicon: Bool) {
        self.efficiencyFlags = Self.parseEfficiencyFlags(cpuNodes: cpuNodes)
        self.isAppleSilicon = isAppleSilicon
    }

    /// `cpuCount` is the number of CPUs the kernel reports. If the device tree does not describe them all
    /// (a virtual machine, an unexpected format), assume the usual Apple Silicon order: E cores first.
    /// Intel has no E cores.
    public func isEfficiencyCore(_ id: Int, cpuCount: Int, efficiencyCoreCount: Int) -> Bool {
        if efficiencyFlags.count >= cpuCount, efficiencyFlags.indices.contains(id) {
            return efficiencyFlags[id]
        }
        return isAppleSilicon && id < efficiencyCoreCount
    }

    /// One flag per logical id, counting up from 0. Empty if a type is unknown or two nodes share an id.
    private static func parseEfficiencyFlags(cpuNodes: [[String: Any]]) -> [Bool] {
        var flagsByID: [Int: Bool] = [:]
        for node in cpuNodes {
            // No id means the kernel was told not to use this CPU, and then it does not report it either.
            guard let id = node["logical-cpu-id"] as? Int else { continue }
            guard let flag = parseEfficiencyFlag(clusterType: node["cluster-type"]),
                  flagsByID.updateValue(flag, forKey: id) == nil else {
                return []
            }
        }

        var flags: [Bool] = []
        while let flag = flagsByID[flags.count] {
            flags.append(flag)
        }
        return flags
    }

    private static func parseEfficiencyFlag(clusterType: Any?) -> Bool? {
        // Device tree strings are NUL-terminated bytes
        guard let bytes = clusterType as? Data else { return nil }
        switch String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self) {
        case "E":
            return true
        case "P", "M":
            // On chips with M clusters macOS calls those cores "Performance" and the P cores "Super"
            return false
        default:
            return nil
        }
    }

    private static func readCPUNodes() -> [[String: Any]] {
        let cpus = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/cpus")
        guard cpus != IO_OBJECT_NULL else { return [] }
        defer { IOObjectRelease(cpus) }

        var iterator: io_iterator_t = IO_OBJECT_NULL
        guard IORegistryEntryGetChildIterator(cpus, kIODeviceTreePlane, &iterator) == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }

        var nodes: [[String: Any]] = []
        var entry = IOIteratorNext(iterator)
        while entry != IO_OBJECT_NULL {
            defer {
                IOObjectRelease(entry)
                entry = IOIteratorNext(iterator)
            }

            var propsRef: Unmanaged<CFMutableDictionary>?
            if IORegistryEntryCreateCFProperties(entry, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
               let props = propsRef?.takeRetainedValue() as? [String: Any] {
                nodes.append(props)
            }
        }
        return nodes
    }
}
