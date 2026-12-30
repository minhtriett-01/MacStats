import Foundation
import Darwin
import CHardwareBridge

public final class CPUCollector: @unchecked Sendable {
    private var previousTicks: [(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32)] = []
    private var rawList = [MPProcessRaw](repeating: MPProcessRaw(), count: 128)
    private var previousProcTimes: [Int32: UInt64] = [:]
    private var previousSampleDate: Date?
    private var lastProcesses: [ProcessMetric] = []

    public init() {}

    /// Without `includeProcesses`, repeats the process list of the last call that had it.
    public func collect(
        performanceCoreCount: Int,
        efficiencyCoreCount: Int,
        includeProcesses: Bool = true
    ) -> (snapshot: CPUSnapshot, processes: [ProcessMetric]) {
        var coreUsages: [CoreUsage] = []
        var totalUserTicks: Double = 0
        var totalSystemTicks: Double = 0
        var totalIdleTicks: Double = 0

        var numCPUs: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0

        let kr = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &numCPUs,
            &cpuInfo,
            &numCPUInfo
        )

        if kr == KERN_SUCCESS, let cpuInfo {
            let stride = Int(CPU_STATE_MAX)
            var currentTicks: [(user: UInt32, system: UInt32, idle: UInt32, nice: UInt32)] = []
            currentTicks.reserveCapacity(Int(numCPUs))

            for i in 0..<Int(numCPUs) {
                let offset = i * stride
                let user = UInt32(bitPattern: cpuInfo[offset + Int(CPU_STATE_USER)])
                let sys = UInt32(bitPattern: cpuInfo[offset + Int(CPU_STATE_SYSTEM)])
                let idle = UInt32(bitPattern: cpuInfo[offset + Int(CPU_STATE_IDLE)])
                let nice = UInt32(bitPattern: cpuInfo[offset + Int(CPU_STATE_NICE)])
                currentTicks.append((user, sys, idle, nice))

                let dUser: Double
                let dSys: Double
                let dIdle: Double
                if i < previousTicks.count {
                    let prev = previousTicks[i]
                    dUser = Double(user &- prev.user) + Double(nice &- prev.nice)
                    dSys = Double(sys &- prev.system)
                    dIdle = Double(idle &- prev.idle)
                } else {
                    dUser = 0
                    dSys = 0
                    dIdle = 1
                }

                totalUserTicks += dUser
                totalSystemTicks += dSys
                totalIdleTicks += dIdle

                let sum = dUser + dSys + dIdle
                let userPct = sum > 0 ? (dUser / sum * 100.0) : 0
                let sysPct = sum > 0 ? (dSys / sum * 100.0) : 0

                // Position says nothing about the core type: M1 lists its E cores first, Ultra repeats E and P per die.
                let isEff = CoreTopology.current.isEfficiencyCore(i, cpuCount: Int(numCPUs), efficiencyCoreCount: efficiencyCoreCount)
                coreUsages.append(CoreUsage(id: i, isEfficiency: isEff, user: userPct, system: sysPct))
            }

            previousTicks = currentTicks
            let deallocSize = vm_size_t(Int(numCPUInfo) * MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: cpuInfo), deallocSize)
        }

        let grandTotal = totalUserTicks + totalSystemTicks + totalIdleTicks
        let userPct = grandTotal > 0 ? (totalUserTicks / grandTotal * 100.0) : 0
        let sysPct = grandTotal > 0 ? (totalSystemTicks / grandTotal * 100.0) : 0
        let idlePct = grandTotal > 0 ? (totalIdleTicks / grandTotal * 100.0) : 100
        let totalPct = min(100, max(0, userPct + sysPct))

        // Load average
        var loads = [Double](repeating: 0, count: 3)
        getloadavg(&loads, 3)

        // Uptime
        var boottime = timeval()
        var size = MemoryLayout<timeval>.size
        var mib: [Int32] = [CTL_KERN, KERN_BOOTTIME]
        var uptime: TimeInterval = ProcessInfo.processInfo.systemUptime
        if sysctl(&mib, 2, &boottime, &size, nil, 0) == 0 && boottime.tv_sec > 0 {
            let bootDate = Date(timeIntervalSince1970: Double(boottime.tv_sec) + Double(boottime.tv_usec) / 1_000_000.0)
            uptime = max(0, Date().timeIntervalSince(bootDate))
        }

        // Processes (shared with MemoryCollector)
        let processes = includeProcesses ? collectProcesses() : lastProcesses
        lastProcesses = processes
        let topCPU = Array(processes.sorted { $0.cpuPercent > $1.cpuPercent }.prefix(6))

        let snapshot = CPUSnapshot(
            totalPercent: totalPct,
            userPercent: userPct,
            systemPercent: sysPct,
            idlePercent: idlePct,
            cores: coreUsages,
            loadAverage1: loads[0],
            loadAverage5: loads[1],
            loadAverage15: loads[2],
            uptimeSeconds: uptime,
            topProcesses: Self.resolvePaths(for: topCPU)
        )
        return (snapshot, processes)
    }

    private func collectProcesses() -> [ProcessMetric] {
        var count = mp_list_processes(&rawList, Int32(rawList.count))
        // A full buffer may have cut the list short: enlarge it, for later polls too, and list again.
        while Int(count) == rawList.count {
            rawList = [MPProcessRaw](repeating: MPProcessRaw(), count: rawList.count * 2)
            count = mp_list_processes(&rawList, Int32(rawList.count))
        }
        let now = Date()
        let elapsedNs: Double
        if let prev = previousSampleDate {
            elapsedNs = max(100_000_000.0, now.timeIntervalSince(prev) * 1_000_000_000.0)
        } else {
            elapsedNs = 0
        }
        previousSampleDate = now

        var newTimes: [Int32: UInt64] = [:]
        newTimes.reserveCapacity(max(0, Int(count)))

        var metrics: [ProcessMetric] = []
        metrics.reserveCapacity(max(0, Int(count)))

        for i in 0..<max(0, Int(count)) {
            var item = rawList[i]
            let pid = item.pid
            let cpuNs = item.cpuTimeNs
            newTimes[pid] = cpuNs

            let cpuPct: Double
            if elapsedNs > 0, let prevNs = previousProcTimes[pid], cpuNs >= prevNs {
                cpuPct = Double(cpuNs - prevNs) / elapsedNs * 100.0
            } else {
                cpuPct = 0
            }

            let name = withUnsafePointer(to: &item.name) {
                $0.withMemoryRebound(to: CChar.self, capacity: 128) {
                    String(cString: $0)
                }
            }

            metrics.append(
                ProcessMetric(
                    id: pid,
                    name: name,
                    path: "", // Only the top lists need it, see resolvePaths(for:)
                    cpuPercent: min(800, max(0, cpuPct)),
                    memoryBytes: item.residentBytes
                )
            )
        }

        previousProcTimes = newTimes
        return metrics
    }

    /// Fills in the executable paths of a top list. collectProcesses() leaves them out: only the icons of
    /// visible rows need them, and looking them up for every process on every poll is expensive.
    static func resolvePaths(for processes: [ProcessMetric]) -> [ProcessMetric] {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        return processes.map { process in
            let length = proc_pidpath(process.id, &buffer, UInt32(buffer.count))
            return ProcessMetric(
                id: process.id,
                name: process.name,
                path: length > 0 ? String(cString: buffer) : "",
                cpuPercent: process.cpuPercent,
                memoryBytes: process.memoryBytes
            )
        }
    }
}
