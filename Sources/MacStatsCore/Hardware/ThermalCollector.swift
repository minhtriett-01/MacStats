import Foundation
import CHardwareBridge

public final class ThermalCollector: @unchecked Sendable {
    private let smc = SMCClient.shared

    public init() {}

    public func collect(headlineMode: HeadlineTempMode, batteryTempC: Double?) -> ThermalSnapshot {
        // 1. Apple Silicon IOHID temperature sensors
        var hidBuffer = [MPHIDTempReading](repeating: MPHIDTempReading(), count: 160)
        let hidCount = mp_hid_read_temperatures(&hidBuffer, Int32(hidBuffer.count))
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
        let smcReadings = smc.readAllTemperatures()

        // 3. Build categorized, deduplicated sensor list
        let readings = SensorCatalog.buildReadings(
            hid: hidReadings,
            smc: smcReadings,
            batteryTempC: batteryTempC
        )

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

        return ThermalSnapshot(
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
    }
}
