import Foundation

public enum MetricModule: String, CaseIterable, Identifiable, Codable, Sendable {
    case thermal
    case cpu
    case memory
    case gpu
    case fan
    case battery
    case power
    case network
    case disk

    public var id: String { rawValue }

    public var sfSymbol: String {
        switch self {
        case .thermal: return "thermometer.medium"
        case .cpu: return "cpu"
        case .memory: return "memorychip"
        case .gpu: return "display"
        case .fan: return "fanblades"
        case .battery: return "battery.75"
        case .power: return "bolt.fill"
        case .network: return "arrow.up.arrow.down"
        case .disk: return "internaldrive"
        }
    }

    public var labelKey: L10nKey {
        switch self {
        case .thermal: return .moduleThermal
        case .cpu: return .moduleCPU
        case .memory: return .moduleMemory
        case .gpu: return .moduleGPU
        case .fan: return .moduleFan
        case .battery: return .moduleBattery
        case .power: return .modulePower
        case .network: return .moduleNetwork
        case .disk: return .moduleDisk
        }
    }
}

public enum PopoverTab: String, CaseIterable, Identifiable, Sendable {
    case overview
    case thermal
    case cpu
    case memory
    case gpu
    case fan
    case battery
    case power
    case network
    case disk

    public var id: String { rawValue }

    public var module: MetricModule? {
        MetricModule(rawValue: rawValue)
    }

    public init(module: MetricModule) {
        self = PopoverTab(rawValue: module.rawValue) ?? .overview
    }

    public var sfSymbol: String {
        switch self {
        case .overview: return "square.grid.2x2"
        default: return module?.sfSymbol ?? "square.grid.2x2"
        }
    }
}

public enum MenuBarStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case stackedLabel
    case iconAndValue
    case valueOnly
    case valueAndBar
    case compact

    public var id: String { rawValue }

    public var labelKey: L10nKey {
        switch self {
        case .stackedLabel: return .styleStackedLabel
        case .iconAndValue: return .styleIconAndValue
        case .valueOnly: return .styleValueOnly
        case .valueAndBar: return .styleValueAndBar
        case .compact: return .styleCompact
        }
    }
}

public enum AppLanguage: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case en
    case vi

    public var id: String { rawValue }

    public var resolved: ResolvedLanguage {
        switch self {
        case .en: return .en
        case .vi: return .vi
        case .system:
            if let first = Locale.preferredLanguages.first?.lowercased(), first.hasPrefix("vi") {
                return .vi
            }
            return .en
        }
    }
}

public enum ResolvedLanguage: String, Sendable {
    case en
    case vi
}

public enum TemperatureUnit: String, CaseIterable, Identifiable, Codable, Sendable {
    case celsius
    case fahrenheit

    public var id: String { rawValue }

    public var symbol: String {
        switch self {
        case .celsius: return "°C"
        case .fahrenheit: return "°F"
        }
    }
}

public enum AppearanceMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }
}

public enum HeadlineTempMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case peak
    case average

    public var id: String { rawValue }
}
