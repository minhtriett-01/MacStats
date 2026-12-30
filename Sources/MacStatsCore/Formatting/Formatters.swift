import Foundation

public enum MPFormat {
    public static func convertTemp(_ celsius: Double, to unit: TemperatureUnit) -> Double {
        switch unit {
        case .celsius: return celsius
        case .fahrenheit: return celsius * 9.0 / 5.0 + 32.0
        }
    }

    public static func temp(_ celsius: Double?, unit: TemperatureUnit, decimals: Int = 0) -> String {
        guard let celsius, celsius.isFinite else { return "--\(unit.symbol)" }
        let value = convertTemp(celsius, to: unit)
        if decimals > 0 {
            return String(format: "%.\(decimals)f%@", value, unit.symbol)
        }
        return String(format: "%.0f%@", value, unit.symbol)
    }

    public static func percent(_ value: Double, decimals: Int = 0) -> String {
        let clamped = value.isFinite ? max(0, min(100, value)) : 0
        if decimals > 0 {
            return String(format: "%.\(decimals)f%%", clamped)
        }
        return String(format: "%.0f%%", clamped)
    }

    public static func bytes(_ value: UInt64, decimals: Int = 1) -> String {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var size = Double(value)
        var idx = 0
        while size >= 1024.0 && idx < units.count - 1 {
            size /= 1024.0
            idx += 1
        }
        if idx == 0 {
            return String(format: "%.0f %@", size, units[idx])
        }
        return String(format: "%.\(decimals)f %@", size, units[idx])
    }

    public static func bytesCompact(_ value: UInt64) -> String {
        let units = ["B", "K", "M", "G", "T"]
        var size = Double(value)
        var idx = 0
        while size >= 1024.0 && idx < units.count - 1 {
            size /= 1024.0
            idx += 1
        }
        if size >= 100 || idx == 0 {
            return String(format: "%.0f%@", size, units[idx])
        }
        return String(format: "%.1f%@", size, units[idx])
    }

    public static func rate(_ bytesPerSec: Double, compact: Bool = false) -> String {
        let safe = bytesPerSec.isFinite ? max(0, bytesPerSec) : 0
        if compact {
            let units = ["B", "K", "M", "G"]
            var size = safe
            var idx = 0
            while size >= 1024.0 && idx < units.count - 1 {
                size /= 1024.0
                idx += 1
            }
            if idx == 0 {
                return String(format: "%.0f%@", size, units[idx])
            }
            if size >= 100 {
                return String(format: "%.0f%@", size, units[idx])
            }
            return String(format: "%.1f%@", size, units[idx])
        }

        let units = ["B/s", "KB/s", "MB/s", "GB/s"]
        var size = safe
        var idx = 0
        while size >= 1024.0 && idx < units.count - 1 {
            size /= 1024.0
            idx += 1
        }
        if idx == 0 {
            return String(format: "%.0f %@", size, units[idx])
        }
        return String(format: "%.1f %@", size, units[idx])
    }

    public static func watts(_ value: Double, showSign: Bool = false) -> String {
        let safe = value.isFinite ? value : 0
        if showSign && abs(safe) >= 0.05 {
            return String(format: "%+.1f W", safe)
        }
        return String(format: "%.1f W", abs(safe))
    }

    public static func wattsCompact(_ value: Double?) -> String {
        guard let value, value.isFinite else { return "--W" }
        let mag = abs(value)
        if mag < 9.95 {
            return String(format: "%.1fW", mag)
        }
        return String(format: "%.0fW", mag)
    }

    public static func rpm(_ value: Double, compact: Bool = false) -> String {
        let safe = value.isFinite ? max(0, value) : 0
        if compact && safe >= 1000 {
            return String(format: "%.1fk", safe / 1000.0)
        }
        return String(format: "%.0f RPM", safe)
    }

    public static func uptime(_ seconds: TimeInterval, language: ResolvedLanguage) -> String {
        let totalMinutes = max(0, Int(seconds) / 60)
        let days = totalMinutes / (24 * 60)
        let hours = (totalMinutes % (24 * 60)) / 60
        let minutes = totalMinutes % 60
        let d = L10n.string(.timeDaysShort, language: language)
        let h = L10n.string(.timeHoursShort, language: language)
        let m = L10n.string(.timeMinutesShort, language: language)
        if days > 0 {
            return "\(days)\(d) \(hours)\(h) \(minutes)\(m)"
        }
        if hours > 0 {
            return "\(hours)\(h) \(minutes)\(m)"
        }
        return "\(minutes)\(m)"
    }

    public static func duration(minutes: Int, language: ResolvedLanguage) -> String {
        let safe = max(0, minutes)
        let h = safe / 60
        let m = safe % 60
        let hUnit = L10n.string(.timeHoursShort, language: language)
        let mUnit = L10n.string(.timeMinutesShort, language: language)
        if h > 0 {
            return "\(h)\(hUnit) \(m)\(mUnit)"
        }
        return "\(m)\(mUnit)"
    }
}
