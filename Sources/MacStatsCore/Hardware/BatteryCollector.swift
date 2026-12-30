import Foundation
import IOKit
import IOKit.ps

public final class BatteryCollector: @unchecked Sendable {
    public init() {}

    public func collect() -> BatterySnapshot {
        let matching = IOServiceMatching("AppleSmartBattery")
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard service != IO_OBJECT_NULL else {
            return BatterySnapshot(hasBattery: false)
        }
        defer { IOObjectRelease(service) }

        var propsRef: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = propsRef?.takeRetainedValue() as? [String: Any] else {
            return collectPowerSourcesFallback()
        }

        let currentCap = intValue(dict["AppleRawCurrentCapacity"]) ?? intValue(dict["CurrentCapacity"]) ?? 0
        let maxCap = intValue(dict["AppleRawMaxCapacity"]) ?? intValue(dict["MaxCapacity"]) ?? 0
        let designCap = intValue(dict["DesignCapacity"]) ?? maxCap

        let pct: Double
        if let rawPct = intValue(dict["CurrentCapacity"]), (dict["AppleRawMaxCapacity"] != nil || rawPct <= 100), intValue(dict["MaxCapacity"]) == 100 {
            pct = Double(rawPct)
        } else if maxCap > 0 {
            pct = min(100, max(0, Double(currentCap) / Double(maxCap) * 100.0))
        } else {
            pct = 0
        }

        let health: Double
        if designCap > 0 && maxCap > 0 {
            health = min(100, max(0, Double(maxCap) / Double(designCap) * 100.0))
        } else {
            health = 100
        }

        let cycles = intValue(dict["CycleCount"]) ?? 0
        let isCharging = boolValue(dict["IsCharging"])
        let isPluggedIn = boolValue(dict["ExternalConnected"])
        let isFull = boolValue(dict["FullyCharged"])

        let voltageMv = doubleValue(dict["Voltage"]) ?? 0
        let voltageV = voltageMv / 1000.0

        // InstantAmperage is signed mA (negative = discharging, positive = charging)
        let rawAmps = signedInt64Value(dict["InstantAmperage"]) ?? signedInt64Value(dict["Amperage"]) ?? 0
        let amps = Double(rawAmps) / 1000.0
        let watts = voltageV * amps

        var tempC: Double?
        if let rawTemp = doubleValue(dict["Temperature"]), rawTemp > 0 {
            let candidate = rawTemp / 100.0
            if SensorCatalog.isValidTemperature(candidate) {
                tempC = candidate
            }
        }

        var adapterWatts: Int?
        if let adapter = dict["AdapterDetails"] as? [String: Any],
           let w = intValue(adapter["Watts"]) {
            adapterWatts = w
        }

        var timeRemaining: Int?
        if let tr = intValue(dict["TimeRemaining"]), tr > 0, tr < 6000 {
            timeRemaining = tr
        } else if isCharging, let tf = intValue(dict["AvgTimeToFull"]), tf > 0, tf < 6000 {
            timeRemaining = tf
        } else if !isPluggedIn, let te = intValue(dict["AvgTimeToEmpty"]), te > 0, te < 6000 {
            timeRemaining = te
        }

        return BatterySnapshot(
            hasBattery: true,
            chargePercent: min(100, max(0, pct)),
            isCharging: isCharging,
            isPluggedIn: isPluggedIn,
            isFullyCharged: isFull,
            powerWatts: watts,
            adapterWatts: adapterWatts,
            healthPercent: health,
            cycleCount: cycles,
            designCapacityMAh: designCap,
            maxCapacityMAh: maxCap,
            currentCapacityMAh: currentCap,
            voltageVolts: voltageV,
            amperageAmps: amps,
            temperatureC: tempC,
            timeRemainingMinutes: timeRemaining
        )
    }

    private func collectPowerSourcesFallback() -> BatterySnapshot {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else {
            return BatterySnapshot(hasBattery: false)
        }
        for src in sources {
            guard let desc = IOPSGetPowerSourceDescription(blob, src)?.takeUnretainedValue() as? [String: Any],
                  let type = desc[kIOPSTypeKey] as? String,
                  type == kIOPSInternalBatteryType else { continue }
            let cur = intValue(desc[kIOPSCurrentCapacityKey]) ?? 0
            let maxC = intValue(desc[kIOPSMaxCapacityKey]) ?? 100
            let pct = maxC > 0 ? Double(cur) / Double(maxC) * 100.0 : 0
            let state = desc[kIOPSPowerSourceStateKey] as? String
            let charging = boolValue(desc[kIOPSIsChargingKey])
            let plugged = state == kIOPSACPowerValue
            return BatterySnapshot(
                hasBattery: true,
                chargePercent: min(100, max(0, pct)),
                isCharging: charging,
                isPluggedIn: plugged,
                isFullyCharged: boolValue(desc[kIOPSIsChargedKey])
            )
        }
        return BatterySnapshot(hasBattery: false)
    }

    private func intValue(_ val: Any?) -> Int? {
        (val as? NSNumber)?.intValue
    }

    private func doubleValue(_ val: Any?) -> Double? {
        (val as? NSNumber)?.doubleValue
    }

    private func signedInt64Value(_ val: Any?) -> Int64? {
        (val as? NSNumber)?.int64Value
    }

    private func boolValue(_ val: Any?) -> Bool {
        (val as? NSNumber)?.boolValue ?? false
    }
}
