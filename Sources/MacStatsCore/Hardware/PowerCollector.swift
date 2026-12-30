import Foundation

public final class PowerCollector: @unchecked Sendable {
    private let smc = SMCClient.shared

    public init() {}

    public static func isValidWatts(_ value: Double) -> Bool {
        value.isFinite && value > 0.01 && value < 400.0
    }

    public static func isStaticBudgetKey(_ key: String) -> Bool {
        let upper = key.uppercased()
        if upper == "PHPB" || upper == "PHPM" {
            return true
        }
        return upper.hasPrefix("PZL")
    }

    public static func classify(key: String) -> (category: PowerSensorCategory, displayName: String) {
        let upper = key.uppercased()
        switch upper {
        case "PSTR":
            return (.system, "System Total")
        case "PDTR":
            return (.dcIn, "DC In / Adapter")
        case "PC0C":
            return (.cpu, "CPU Core")
        case "PCPC":
            return (.cpu, "CPU Package")
        case "PC0R":
            return (.cpu, "CPU Rail")
        case "PG0R":
            return (.gpu, "GPU Rail")
        case "PCPG":
            return (.gpu, "GPU Package")
        case "PM0R":
            return (.memory, "Memory Rail")
        case "PMVR":
            return (.memory, "Memory VRM")
        case "PB0R":
            return (.battery, "Battery Rail")
        case "PBLC":
            return (.battery, "Battery Logic")
        case "PHPC":
            return (.system, "Platform Controller")
        default:
            if upper.hasPrefix("PG") {
                return (.gpu, "GPU \(key)")
            }
            if upper.hasPrefix("PC") {
                return (.cpu, "CPU \(key)")
            }
            if upper.hasPrefix("PM") {
                return (.memory, "Memory \(key)")
            }
            if upper.hasPrefix("PB") {
                return (.battery, "Battery \(key)")
            }
            if upper.hasPrefix("PH") {
                return (.system, "System \(key)")
            }
            return (.other, key)
        }
    }

    public static func buildSnapshot(
        smcPower: [(key: String, watts: Double)],
        battery: BatterySnapshot
    ) -> PowerSnapshot {
        var seen = Set<String>()
        var readings: [PowerSensorReading] = []
        readings.reserveCapacity(smcPower.count)

        var systemTotalWatts: Double?
        var dcInWatts: Double?

        for entry in smcPower {
            guard isValidWatts(entry.watts) else { continue }
            let upperKey = entry.key.uppercased()
            guard !isStaticBudgetKey(upperKey) else { continue }
            guard seen.insert(upperKey).inserted else { continue }

            let info = classify(key: upperKey)
            let reading = PowerSensorReading(
                id: "smc:\(upperKey)",
                key: upperKey,
                displayName: info.displayName,
                category: info.category,
                watts: entry.watts
            )
            readings.append(reading)

            if upperKey == "PSTR" {
                systemTotalWatts = entry.watts
            } else if upperKey == "PDTR" {
                dcInWatts = entry.watts
            }
        }

        readings.sort { lhs, rhs in
            if lhs.watts == rhs.watts {
                return lhs.key < rhs.key
            }
            return lhs.watts > rhs.watts
        }

        let isFromBatteryFallback = systemTotalWatts == nil && abs(battery.powerWatts) > 0.05

        return PowerSnapshot(
            systemTotalWatts: systemTotalWatts,
            dcInWatts: dcInWatts,
            batteryWatts: battery.powerWatts,
            isFromBatteryFallback: isFromBatteryFallback,
            isCharging: battery.isCharging,
            isPluggedIn: battery.isPluggedIn,
            adapterWatts: battery.adapterWatts,
            sensors: readings
        )
    }

    public func collect(battery: BatterySnapshot) -> PowerSnapshot {
        let smcPower = smc.readAllPowerSensors()
        return Self.buildSnapshot(smcPower: smcPower, battery: battery)
    }
}
