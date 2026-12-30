import Foundation
import Combine

@MainActor
public final class AppSettings: ObservableObject {
    private let defaults: UserDefaults

    private enum Keys {
        static let language = "ms.language"
        static let temperatureUnit = "ms.temperatureUnit"
        static let refreshInterval = "ms.refreshInterval"
        static let appearance = "ms.appearance"
        static let headlineTempMode = "ms.headlineTempMode"
        static let highTempAlertEnabled = "ms.highTempAlertEnabled"
        static let highTempThresholdC = "ms.highTempThresholdC"
        static let restoreFansOnQuit = "ms.restoreFansOnQuit"
        static let launchAtLogin = "ms.launchAtLogin"
        static let enabledModules = "ms.enabledModules"
        static let menuBarModules = "ms.menuBarModules.v2"
        static let menuBarStyles = "ms.menuBarStyles.v2"
    }

    @Published public var language: AppLanguage {
        didSet { defaults.set(language.rawValue, forKey: Keys.language) }
    }

    @Published public var temperatureUnit: TemperatureUnit {
        didSet { defaults.set(temperatureUnit.rawValue, forKey: Keys.temperatureUnit) }
    }

    @Published public var refreshInterval: Double {
        didSet { defaults.set(refreshInterval, forKey: Keys.refreshInterval) }
    }

    @Published public var appearance: AppearanceMode {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    @Published public var headlineTempMode: HeadlineTempMode {
        didSet { defaults.set(headlineTempMode.rawValue, forKey: Keys.headlineTempMode) }
    }

    @Published public var highTempAlertEnabled: Bool {
        didSet { defaults.set(highTempAlertEnabled, forKey: Keys.highTempAlertEnabled) }
    }

    @Published public var highTempThresholdC: Double {
        didSet { defaults.set(highTempThresholdC, forKey: Keys.highTempThresholdC) }
    }

    @Published public var restoreFansOnQuit: Bool {
        didSet { defaults.set(restoreFansOnQuit, forKey: Keys.restoreFansOnQuit) }
    }

    @Published public var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }

    @Published public var enabledModules: Set<MetricModule> {
        didSet { saveSet(enabledModules, key: Keys.enabledModules) }
    }

    @Published public var menuBarModules: Set<MetricModule> {
        didSet { saveSet(menuBarModules, key: Keys.menuBarModules) }
    }

    @Published public var menuBarStyles: [MetricModule: MenuBarStyle] {
        didSet { saveStyles(menuBarStyles) }
    }

    public var resolvedLanguage: ResolvedLanguage {
        language.resolved
    }

    public init(
        defaults: UserDefaults = .standard,
        hasBattery: Bool? = nil,
        fanCount: Int? = nil
    ) {
        self.defaults = defaults

        let sysInfo = SystemInfo.current
        let resolvedHasBattery = hasBattery ?? sysInfo.hasBattery
        let resolvedFanCount = fanCount ?? sysInfo.fanCount

        self.language = AppLanguage(rawValue: defaults.string(forKey: Keys.language) ?? "") ?? .system
        self.temperatureUnit = TemperatureUnit(rawValue: defaults.string(forKey: Keys.temperatureUnit) ?? "") ?? .celsius

        let storedInterval = defaults.double(forKey: Keys.refreshInterval)
        self.refreshInterval = storedInterval > 0 ? storedInterval : 2.0

        self.appearance = AppearanceMode(rawValue: defaults.string(forKey: Keys.appearance) ?? "") ?? .system
        self.headlineTempMode = HeadlineTempMode(rawValue: defaults.string(forKey: Keys.headlineTempMode) ?? "") ?? .peak

        if defaults.object(forKey: Keys.highTempAlertEnabled) != nil {
            self.highTempAlertEnabled = defaults.bool(forKey: Keys.highTempAlertEnabled)
        } else {
            self.highTempAlertEnabled = true
        }

        let storedThreshold = defaults.double(forKey: Keys.highTempThresholdC)
        self.highTempThresholdC = storedThreshold >= 50 ? storedThreshold : 85.0

        if defaults.object(forKey: Keys.restoreFansOnQuit) != nil {
            self.restoreFansOnQuit = defaults.bool(forKey: Keys.restoreFansOnQuit)
        } else {
            self.restoreFansOnQuit = true
        }

        self.launchAtLogin = defaults.bool(forKey: Keys.launchAtLogin)

        if let rawEnabled = defaults.stringArray(forKey: Keys.enabledModules) {
            self.enabledModules = Set(rawEnabled.compactMap(MetricModule.init(rawValue:)))
        } else {
            self.enabledModules = Set(MetricModule.allCases)
        }

        if let rawMenuBar = defaults.stringArray(forKey: Keys.menuBarModules) {
            self.menuBarModules = Set(rawMenuBar.compactMap(MetricModule.init(rawValue:)))
        } else {
            self.menuBarModules = Self.defaultMenuBarModules(hasBattery: resolvedHasBattery, fanCount: resolvedFanCount)
        }

        if let rawStyles = defaults.dictionary(forKey: Keys.menuBarStyles) as? [String: String] {
            var map: [MetricModule: MenuBarStyle] = [:]
            for (k, v) in rawStyles {
                if let mod = MetricModule(rawValue: k), let style = MenuBarStyle(rawValue: v) {
                    map[mod] = style
                }
            }
            self.menuBarStyles = map
        } else {
            self.menuBarStyles = Dictionary(
                uniqueKeysWithValues: MetricModule.allCases.map { ($0, .stackedLabel) }
            )
        }
    }

    nonisolated public static func defaultMenuBarModules(hasBattery: Bool, fanCount: Int) -> Set<MetricModule> {
        var set: Set<MetricModule> = [.thermal, .cpu, .memory, .power, .network]
        if hasBattery {
            set.insert(.battery)
        }
        if fanCount > 0 {
            set.insert(.fan)
        }
        return set
    }

    public func isMonitoringEnabled(_ module: MetricModule) -> Bool {
        enabledModules.contains(module)
    }

    public func setMonitoringEnabled(_ module: MetricModule, enabled: Bool) {
        if enabled {
            enabledModules.insert(module)
        } else {
            enabledModules.remove(module)
            menuBarModules.remove(module)
        }
    }

    public func isShownInMenuBar(_ module: MetricModule) -> Bool {
        enabledModules.contains(module) && menuBarModules.contains(module)
    }

    public func setShownInMenuBar(_ module: MetricModule, shown: Bool) {
        if shown {
            enabledModules.insert(module)
            menuBarModules.insert(module)
        } else {
            menuBarModules.remove(module)
        }
    }

    public func style(for module: MetricModule) -> MenuBarStyle {
        menuBarStyles[module] ?? .stackedLabel
    }

    public func setStyle(_ style: MenuBarStyle, for module: MetricModule) {
        menuBarStyles[module] = style
    }

    public func toggleLanguageQuick() {
        switch resolvedLanguage {
        case .en: language = .vi
        case .vi: language = .en
        }
    }

    public func t(_ key: L10nKey) -> String {
        L10n.string(key, language: resolvedLanguage)
    }

    private func saveSet(_ set: Set<MetricModule>, key: String) {
        defaults.set(set.map(\.rawValue).sorted(), forKey: key)
    }

    private func saveStyles(_ styles: [MetricModule: MenuBarStyle]) {
        var raw: [String: String] = [:]
        for (k, v) in styles {
            raw[k.rawValue] = v.rawValue
        }
        defaults.set(raw, forKey: Keys.menuBarStyles)
    }
}
