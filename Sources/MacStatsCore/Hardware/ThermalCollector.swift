import Foundation
import CHardwareBridge

public final class ThermalCollector: @unchecked Sendable {
    typealias SensorFilter = (_ rawName: String, _ source: SensorSource) -> Bool
    typealias RawReadings = (hid: [(name: String, celsius: Double)], smc: [(key: String, celsius: Double)])

    private let readSensors: (_ isWanted: SensorFilter) -> RawReadings
    private var isComputeByName: [String: Bool] = [:]
    private var lastFull: ThermalSnapshot?

    public convenience init() {
        self.init(readSensors: Self.readHardware)
    }

    init(readSensors: @escaping (_ isWanted: SensorFilter) -> RawReadings) {
        self.readSensors = readSensors
    }

    private static func readHardware(_ isWanted: SensorFilter) -> RawReadings {
        // 1. Apple Silicon IOHID temperature sensors
        var hidBuffer = [MPHIDTempReading](repeating: MPHIDTempReading(), count: 160)
        let hidCount = mp_hid_read_temperatures(&hidBuffer, Int32(hidBuffer.count)) { name in
            isWanted(String(cString: name!), .iohid)
        }
        var hidReadings: [(name: String, celsius: Double)] = []
        if hidCount > 0 {
            hidReadings.reserveCapacity(Int(hidCount))
            for i in 0..<Int(hidCount) {
                var item = hidBuffer[i]
                let name = withUnsafePointer(to: &item.name) {
                    $0.withMemoryRebound(to: CChar.self, capacity: 64) {
                        String(cString: $0)
                    }
                }
                hidReadings.append((name: name, celsius: item.value))
            }
        }

        // 2. SMC temperature keys (Intel + Apple Silicon supplemental)
        let smcReadings = SMCClient.shared.readAllTemperatures { isWanted($0, .smc) }

        return (hidReadings, smcReadings)
    }

    /// With `computeOnly`, reads just the CPU, GPU and SoC sensors behind the headline and repeats the
    /// sensor list, SSD and battery temperature of the last full read. The first read is always full.
    public func collect(
        headlineMode: HeadlineTempMode,
        batteryTempC: Double?,
        computeOnly: Bool = false
    ) -> ThermalSnapshot {
        let details = computeOnly ? lastFull : nil
        let raw = readSensors { name, source in
            details == nil || isComputeSensor(name, source)
        }

        // 3. Build categorized, deduplicated sensor list
        let readings = SensorCatalog.buildReadings(
            hid: raw.hid,
            smc: raw.smc,
            batteryTempC: batteryTempC
        )
        if details != nil, !readings.contains(where: { $0.category.isCompute }) {
            // No compute sensor to go by: the headline falls back to all the others, so read them too
            return collect(headlineMode: headlineMode, batteryTempC: batteryTempC)
        }

        let summary = SensorCatalog.summarize(readings: readings, headlineMode: headlineMode)

        // 4. macOS Thermal State
        let level: ThermalLevel
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: level = .nominal
        case .fair: level = .fair
        case .serious: level = .serious
        case .critical: level = .critical
        @unknown default: level = .nominal
        }

        // 5. IOPM CPU Power Status (Throttling limits)
        var speedLimit: Int32 = 100
        var schedulerLimit: Int32 = 100
        var availableCPUs: Int32 = 0
        var isKnown = false
        mp_read_cpu_power_status(&speedLimit, &schedulerLimit, &availableCPUs, &isKnown)

        var snapshot = ThermalSnapshot(
            headlineTempC: summary.headline,
            averageCPUTempC: summary.avgCPU,
            peakTempC: summary.peak,
            gpuTempC: summary.gpu,
            socTempC: summary.soc,
            ssdTempC: summary.ssd,
            batteryTempC: summary.battery,
            thermalLevel: level,
            cpuSpeedLimit: Int(speedLimit),
            schedulerLimit: Int(schedulerLimit),
            availableCPUs: Int(availableCPUs),
            isThrottlingKnown: isKnown,
            sensors: readings
        )
        if let details {
            snapshot.ssdTempC = details.ssdTempC
            snapshot.batteryTempC = details.batteryTempC
            snapshot.sensors = details.sensors
        } else {
            lastFull = snapshot
        }
        return snapshot
    }

    /// Judged by name, so that a sensor can be left out before it is read. Each name is looked up once.
    private func isComputeSensor(_ rawName: String, _ source: SensorSource) -> Bool {
        if let known = isComputeByName[rawName] {
            return known
        }
        let isCompute = SensorCatalog.categorize(rawName: rawName, source: source).category.isCompute
        isComputeByName[rawName] = isCompute
        return isCompute
    }
}
