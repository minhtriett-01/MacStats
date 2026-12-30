import Foundation

public enum SensorCatalog {
    public static func isValidTemperature(_ celsius: Double) -> Bool {
        celsius.isFinite && celsius > 5.0 && celsius < 125.0
    }

    public static func categorize(rawName: String, source: SensorSource) -> (category: SensorCategory, displayName: String) {
        if source == .battery {
            return (.battery, "Battery Gas Gauge")
        }

        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()

        // MARK: Apple Silicon IOHID sensor patterns
        if lower.hasPrefix("pacc mtr temp sensor") {
            let suffix = trimmed.replacingOccurrences(of: "pACC MTR Temp Sensor", with: "", options: .caseInsensitive).trimmingCharacters(in: .whitespaces)
            return (.cpuPerformance, suffix.isEmpty ? "P-Core" : "P-Core \(suffix)")
        }
        if lower.hasPrefix("eacc mtr temp sensor") {
            let suffix = trimmed.replacingOccurrences(of: "eACC MTR Temp Sensor", with: "", options: .caseInsensitive).trimmingCharacters(in: .whitespaces)
            return (.cpuEfficiency, suffix.isEmpty ? "E-Core" : "E-Core \(suffix)")
        }
        if lower.hasPrefix("soc mtr temp sensor") {
            let suffix = trimmed.replacingOccurrences(of: "SOC MTR Temp Sensor", with: "", options: .caseInsensitive).trimmingCharacters(in: .whitespaces)
            return (.soc, suffix.isEmpty ? "SoC" : "SoC \(suffix)")
        }
        if lower.contains("pmu tdie") {
            let suffix = trimmed.replacingOccurrences(of: "PMU tdie", with: "", options: .caseInsensitive).trimmingCharacters(in: .whitespaces)
            return (.soc, suffix.isEmpty ? "PMU Die" : "PMU Die \(suffix)")
        }
        if lower.contains("pmu tdev") {
            let suffix = trimmed.replacingOccurrences(of: "PMU tdev", with: "", options: .caseInsensitive).trimmingCharacters(in: .whitespaces)
            return (.enclosure, suffix.isEmpty ? "PMU Dev" : "PMU Dev \(suffix)")
        }
        if lower.contains("nand") {
            return (.ssd, "SSD NAND \(trimmed.replacingOccurrences(of: "NAND ", with: ""))")
        }
        if lower.contains("gas gauge battery") || lower.contains("battery") {
            return (.battery, "Battery")
        }
        if lower.contains("ane mtr") {
            return (.soc, "Neural Engine")
        }
        if lower.contains("gpu mtr") || lower.contains("agx") {
            return (.gpu, trimmed)
        }
        if lower.contains("isp mtr") {
            return (.soc, "ISP")
        }
        if lower.contains("pmgr") {
            return (.soc, trimmed)
        }
        if lower.contains("wireless") || lower.contains("wifi") {
            return (.enclosure, "Wi-Fi")
        }

        // MARK: SMC 4-char keys (Apple Silicon & Intel)
        if trimmed.count == 4 && trimmed.hasPrefix("T") {
            // Intel specific known keys
            let knownIntel: [String: (SensorCategory, String)] = [
                "TC0P": (.cpuPerformance, "CPU Proximity"),
                "TC0D": (.cpuPerformance, "CPU Die"),
                "TC0E": (.cpuPerformance, "CPU Die E"),
                "TC0F": (.cpuPerformance, "CPU Die F"),
                "TCXC": (.cpuPerformance, "CPU PECI"),
                "TC1C": (.cpuPerformance, "CPU Core 1"),
                "TC2C": (.cpuPerformance, "CPU Core 2"),
                "TC3C": (.cpuPerformance, "CPU Core 3"),
                "TC4C": (.cpuPerformance, "CPU Core 4"),
                "TC5C": (.cpuPerformance, "CPU Core 5"),
                "TC6C": (.cpuPerformance, "CPU Core 6"),
                "TC7C": (.cpuPerformance, "CPU Core 7"),
                "TC8C": (.cpuPerformance, "CPU Core 8"),
                "TG0P": (.gpu, "GPU Proximity"),
                "TG0D": (.gpu, "GPU Die"),
                "TGDD": (.gpu, "GPU Die"),
                "TG0H": (.gpu, "GPU Heatsink"),
                "TB0T": (.battery, "Battery Max"),
                "TB1T": (.battery, "Battery 1"),
                "TB2T": (.battery, "Battery 2"),
                "TM0P": (.soc, "Memory Proximity"),
                "TA0P": (.enclosure, "Ambient"),
                "Tw0P": (.enclosure, "Airport / Wi-Fi"),
                "TH0a": (.ssd, "Storage A"),
                "TH0b": (.ssd, "Storage B"),
                "TH0x": (.ssd, "SSD Controller"),
                "Ts0P": (.enclosure, "Palm Rest"),
                "Ts1P": (.enclosure, "Palm Rest 2"),
                "TPCD": (.soc, "Platform Controller")
            ]
            if let mapped = knownIntel[trimmed] {
                return mapped
            }

            let second = trimmed[trimmed.index(after: trimmed.startIndex)]
            switch second {
            case "p":
                return (.cpuPerformance, "P-Core \(trimmed)")
            case "e":
                return (.cpuEfficiency, "E-Core \(trimmed)")
            case "C":
                return (.cpuPerformance, "CPU \(trimmed)")
            case "g", "G":
                return (.gpu, "GPU \(trimmed)")
            case "S", "s", "M":
                return (.soc, "SoC \(trimmed)")
            case "H", "N":
                return (.ssd, "SSD \(trimmed)")
            case "B":
                return (.battery, "Battery \(trimmed)")
            case "a", "A", "w", "f":
                return (.enclosure, "Enclosure \(trimmed)")
            default:
                return (.other, trimmed)
            }
        }

        return (.other, trimmed)
    }

    public static func buildReadings(
        hid: [(name: String, celsius: Double)],
        smc: [(key: String, celsius: Double)],
        batteryTempC: Double?
    ) -> [SensorReading] {
        var readings: [SensorReading] = []
        var seenIDs = Set<String>()

        func appendReading(source: SensorSource, rawName: String, celsius: Double) {
            guard isValidTemperature(celsius) else { return }
            let id = "\(source.rawValue):\(rawName)"
            guard !seenIDs.contains(id) else { return }
            seenIDs.insert(id)
            let mapped = categorize(rawName: rawName, source: source)
            readings.append(
                SensorReading(
                    id: id,
                    rawName: rawName,
                    displayName: mapped.displayName,
                    category: mapped.category,
                    source: source,
                    celsius: celsius
                )
            )
        }

        // Prefer IOHID on Apple Silicon (richer descriptive names)
        for item in hid {
            appendReading(source: .iohid, rawName: item.name, celsius: item.celsius)
        }

        // Include SMC readings (covers Intel Macs + additional Apple Silicon GPU/SSD keys)
        for item in smc {
            appendReading(source: .smc, rawName: item.key, celsius: item.celsius)
        }

        // Add AppleSmartBattery temperature if not already represented by gas gauge
        if let batteryTempC, isValidTemperature(batteryTempC) {
            let hasBatterySensor = readings.contains { $0.category == .battery }
            if !hasBatterySensor {
                appendReading(source: .battery, rawName: "AppleSmartBattery", celsius: batteryTempC)
            }
        }

        return readings.sorted {
            if $0.category == $1.category {
                return $0.celsius > $1.celsius
            }
            return $0.category.rawValue < $1.category.rawValue
        }
    }

    public static func summarize(
        readings: [SensorReading],
        headlineMode: HeadlineTempMode
    ) -> (
        headline: Double?,
        avgCPU: Double?,
        peak: Double?,
        gpu: Double?,
        soc: Double?,
        ssd: Double?,
        battery: Double?
    ) {
        let cpuTemps = readings.filter { $0.category == .cpuPerformance || $0.category == .cpuEfficiency }.map(\.celsius)
        let avgCPU = cpuTemps.isEmpty ? nil : cpuTemps.reduce(0, +) / Double(cpuTemps.count)

        let computeTemps = readings.filter {
            $0.category == .cpuPerformance || $0.category == .cpuEfficiency || $0.category == .gpu || $0.category == .soc
        }.map(\.celsius)
        let peak = computeTemps.max() ?? readings.map(\.celsius).max()

        let gpuTemps = readings.filter { $0.category == .gpu }.map(\.celsius)
        let gpu = gpuTemps.max()

        let socTemps = readings.filter { $0.category == .soc }.map(\.celsius)
        let soc = socTemps.isEmpty ? nil : socTemps.reduce(0, +) / Double(socTemps.count)

        let ssdTemps = readings.filter { $0.category == .ssd }.map(\.celsius)
        let ssd = ssdTemps.max()

        let batteryTemps = readings.filter { $0.category == .battery }.map(\.celsius)
        let battery = batteryTemps.max()

        let headline: Double?
        switch headlineMode {
        case .peak:
            headline = peak ?? avgCPU ?? soc ?? battery
        case .average:
            headline = avgCPU ?? soc ?? peak ?? battery
        }

        return (headline, avgCPU, peak, gpu, soc, ssd, battery)
    }
}
