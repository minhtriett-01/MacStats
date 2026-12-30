import Foundation

// MARK: - Ring Buffer

public struct RingBuffer<Element>: Sendable where Element: Sendable {
    public let capacity: Int
    private var storage: [Element] = []

    public init(capacity: Int = 60) {
        self.capacity = max(1, capacity)
        self.storage.reserveCapacity(self.capacity)
    }

    public mutating func append(_ element: Element) {
        if storage.count >= capacity {
            storage.removeFirst(storage.count - capacity + 1)
        }
        storage.append(element)
    }

    public mutating func removeAll() {
        storage.removeAll(keepingCapacity: true)
    }

    public var values: [Element] { storage }
    public var latest: Element? { storage.last }
    public var count: Int { storage.count }
    public var isEmpty: Bool { storage.isEmpty }
}

// MARK: - Thermal

public enum ThermalLevel: String, Codable, Sendable {
    case nominal
    case fair
    case serious
    case critical

    public var severityRank: Int {
        switch self {
        case .nominal: return 0
        case .fair: return 1
        case .serious: return 2
        case .critical: return 3
        }
    }
}

public enum SensorCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case cpuPerformance
    case cpuEfficiency
    case gpu
    case soc
    case ssd
    case battery
    case enclosure
    case other

    public var id: String { rawValue }

    /// CPU, GPU and SoC sensors, the ones the headline temperature is made of.
    public var isCompute: Bool {
        self == .cpuPerformance || self == .cpuEfficiency || self == .gpu || self == .soc
    }

    public var labelKey: L10nKey {
        switch self {
        case .cpuPerformance: return .sensorCatCPUPerf
        case .cpuEfficiency: return .sensorCatCPUEff
        case .gpu: return .sensorCatGPU
        case .soc: return .sensorCatSoC
        case .ssd: return .sensorCatSSD
        case .battery: return .sensorCatBattery
        case .enclosure: return .sensorCatEnclosure
        case .other: return .sensorCatOther
        }
    }
}

public enum SensorSource: String, Codable, Sendable {
    case iohid
    case smc
    case battery
}

public struct SensorReading: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let rawName: String
    public let displayName: String
    public let category: SensorCategory
    public let source: SensorSource
    public let celsius: Double

    public init(
        id: String,
        rawName: String,
        displayName: String,
        category: SensorCategory,
        source: SensorSource,
        celsius: Double
    ) {
        self.id = id
        self.rawName = rawName
        self.displayName = displayName
        self.category = category
        self.source = source
        self.celsius = celsius
    }
}

public struct ThermalSnapshot: Codable, Sendable {
    public var headlineTempC: Double?
    public var averageCPUTempC: Double?
    public var peakTempC: Double?
    public var gpuTempC: Double?
    public var socTempC: Double?
    public var ssdTempC: Double?
    public var batteryTempC: Double?
    public var thermalLevel: ThermalLevel
    public var cpuSpeedLimit: Int
    public var schedulerLimit: Int
    public var availableCPUs: Int
    public var isThrottlingKnown: Bool
    public var sensors: [SensorReading]

    public var isThrottling: Bool {
        thermalLevel.severityRank >= 2 || cpuSpeedLimit < 100 || schedulerLimit < 100
    }

    public var groupedSensors: [(category: SensorCategory, readings: [SensorReading])] {
        SensorCategory.allCases.compactMap { category in
            let list = sensors
                .filter { $0.category == category }
                .sorted { $0.celsius > $1.celsius }
            return list.isEmpty ? nil : (category, list)
        }
    }

    public init(
        headlineTempC: Double? = nil,
        averageCPUTempC: Double? = nil,
        peakTempC: Double? = nil,
        gpuTempC: Double? = nil,
        socTempC: Double? = nil,
        ssdTempC: Double? = nil,
        batteryTempC: Double? = nil,
        thermalLevel: ThermalLevel = .nominal,
        cpuSpeedLimit: Int = 100,
        schedulerLimit: Int = 100,
        availableCPUs: Int = 0,
        isThrottlingKnown: Bool = false,
        sensors: [SensorReading] = []
    ) {
        self.headlineTempC = headlineTempC
        self.averageCPUTempC = averageCPUTempC
        self.peakTempC = peakTempC
        self.gpuTempC = gpuTempC
        self.socTempC = socTempC
        self.ssdTempC = ssdTempC
        self.batteryTempC = batteryTempC
        self.thermalLevel = thermalLevel
        self.cpuSpeedLimit = cpuSpeedLimit
        self.schedulerLimit = schedulerLimit
        self.availableCPUs = availableCPUs
        self.isThrottlingKnown = isThrottlingKnown
        self.sensors = sensors
    }
}

// MARK: - CPU

public struct CoreUsage: Identifiable, Codable, Sendable {
    public let id: Int
    public let isEfficiency: Bool
    public let user: Double
    public let system: Double

    public var total: Double { min(100, max(0, user + system)) }

    public init(id: Int, isEfficiency: Bool, user: Double, system: Double) {
        self.id = id
        self.isEfficiency = isEfficiency
        self.user = user
        self.system = system
    }
}

public struct ProcessMetric: Identifiable, Codable, Sendable {
    public let id: Int32
    public let name: String
    public let path: String
    public let cpuPercent: Double
    public let memoryBytes: UInt64

    public init(id: Int32, name: String, path: String, cpuPercent: Double, memoryBytes: UInt64) {
        self.id = id
        self.name = name
        self.path = path
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
    }
}

public struct CPUSnapshot: Codable, Sendable {
    public var totalPercent: Double
    public var userPercent: Double
    public var systemPercent: Double
    public var idlePercent: Double
    public var cores: [CoreUsage]
    public var loadAverage1: Double
    public var loadAverage5: Double
    public var loadAverage15: Double
    public var uptimeSeconds: TimeInterval
    public var topProcesses: [ProcessMetric]

    public init(
        totalPercent: Double = 0,
        userPercent: Double = 0,
        systemPercent: Double = 0,
        idlePercent: Double = 100,
        cores: [CoreUsage] = [],
        loadAverage1: Double = 0,
        loadAverage5: Double = 0,
        loadAverage15: Double = 0,
        uptimeSeconds: TimeInterval = 0,
        topProcesses: [ProcessMetric] = []
    ) {
        self.totalPercent = totalPercent
        self.userPercent = userPercent
        self.systemPercent = systemPercent
        self.idlePercent = idlePercent
        self.cores = cores
        self.loadAverage1 = loadAverage1
        self.loadAverage5 = loadAverage5
        self.loadAverage15 = loadAverage15
        self.uptimeSeconds = uptimeSeconds
        self.topProcesses = topProcesses
    }
}

// MARK: - Memory

public enum MemoryPressureLevel: String, Codable, Sendable {
    case normal
    case warning
    case critical
}

public struct MemorySnapshot: Codable, Sendable {
    public var totalBytes: UInt64
    public var appBytes: UInt64
    public var wiredBytes: UInt64
    public var compressedBytes: UInt64
    public var cachedBytes: UInt64
    public var freeBytes: UInt64
    public var swapUsedBytes: UInt64
    public var swapTotalBytes: UInt64
    public var pressure: MemoryPressureLevel
    public var topProcesses: [ProcessMetric]

    public var usedBytes: UInt64 { appBytes + wiredBytes + compressedBytes }
    public var usedPercent: Double {
        guard totalBytes > 0 else { return 0 }
        return min(100, max(0, Double(usedBytes) / Double(totalBytes) * 100.0))
    }

    public init(
        totalBytes: UInt64 = 0,
        appBytes: UInt64 = 0,
        wiredBytes: UInt64 = 0,
        compressedBytes: UInt64 = 0,
        cachedBytes: UInt64 = 0,
        freeBytes: UInt64 = 0,
        swapUsedBytes: UInt64 = 0,
        swapTotalBytes: UInt64 = 0,
        pressure: MemoryPressureLevel = .normal,
        topProcesses: [ProcessMetric] = []
    ) {
        self.totalBytes = totalBytes
        self.appBytes = appBytes
        self.wiredBytes = wiredBytes
        self.compressedBytes = compressedBytes
        self.cachedBytes = cachedBytes
        self.freeBytes = freeBytes
        self.swapUsedBytes = swapUsedBytes
        self.swapTotalBytes = swapTotalBytes
        self.pressure = pressure
        self.topProcesses = topProcesses
    }
}

// MARK: - GPU

public struct GPUSnapshot: Codable, Sendable {
    public var name: String
    public var coreCount: Int?
    public var deviceUtilization: Double
    public var rendererUtilization: Double
    public var tilerUtilization: Double
    public var memoryUsedBytes: UInt64
    public var memoryAllocatedBytes: UInt64
    public var temperatureC: Double?

    public init(
        name: String = "GPU",
        coreCount: Int? = nil,
        deviceUtilization: Double = 0,
        rendererUtilization: Double = 0,
        tilerUtilization: Double = 0,
        memoryUsedBytes: UInt64 = 0,
        memoryAllocatedBytes: UInt64 = 0,
        temperatureC: Double? = nil
    ) {
        self.name = name
        self.coreCount = coreCount
        self.deviceUtilization = deviceUtilization
        self.rendererUtilization = rendererUtilization
        self.tilerUtilization = tilerUtilization
        self.memoryUsedBytes = memoryUsedBytes
        self.memoryAllocatedBytes = memoryAllocatedBytes
        self.temperatureC = temperatureC
    }
}

// MARK: - Fan & Cooling

public enum FanMode: String, Codable, Sendable {
    case auto
    case manual
}

public enum FanPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case auto
    case silent
    case balanced
    case cool
    case max

    public var id: String { rawValue }

    public var fraction: Double? {
        switch self {
        case .auto: return nil
        case .silent: return 0.15
        case .balanced: return 0.45
        case .cool: return 0.75
        case .max: return 1.0
        }
    }

    public var labelKey: L10nKey {
        switch self {
        case .auto: return .fanPresetAuto
        case .silent: return .fanPresetSilent
        case .balanced: return .fanPresetBalanced
        case .cool: return .fanPresetCool
        case .max: return .fanPresetMax
        }
    }
}

public struct FanInfo: Identifiable, Codable, Sendable {
    public let id: Int
    public var name: String
    public var currentRPM: Double
    public var minRPM: Double
    public var maxRPM: Double
    public var targetRPM: Double
    public var mode: FanMode

    public var speedPercent: Double {
        guard maxRPM > minRPM else { return currentRPM > 0 ? 50 : 0 }
        return min(100, max(0, (currentRPM - minRPM) / (maxRPM - minRPM) * 100.0))
    }

    public init(
        id: Int,
        name: String,
        currentRPM: Double,
        minRPM: Double,
        maxRPM: Double,
        targetRPM: Double,
        mode: FanMode
    ) {
        self.id = id
        self.name = name
        self.currentRPM = currentRPM
        self.minRPM = minRPM
        self.maxRPM = maxRPM
        self.targetRPM = targetRPM
        self.mode = mode
    }
}

public struct FanSnapshot: Codable, Sendable {
    public var fans: [FanInfo]
    public var isFanless: Bool { fans.isEmpty }
    public var hasManualOverride: Bool { fans.contains { $0.mode == .manual } }

    public init(fans: [FanInfo] = []) {
        self.fans = fans
    }
}

// MARK: - Battery

public struct BatterySnapshot: Codable, Sendable {
    public var hasBattery: Bool
    public var chargePercent: Double
    public var isCharging: Bool
    public var isPluggedIn: Bool
    public var isFullyCharged: Bool
    public var powerWatts: Double
    public var adapterWatts: Int?
    public var healthPercent: Double
    public var cycleCount: Int
    public var designCapacityMAh: Int
    public var maxCapacityMAh: Int
    public var currentCapacityMAh: Int
    public var voltageVolts: Double
    public var amperageAmps: Double
    public var temperatureC: Double?
    public var timeRemainingMinutes: Int?

    public init(
        hasBattery: Bool = false,
        chargePercent: Double = 0,
        isCharging: Bool = false,
        isPluggedIn: Bool = false,
        isFullyCharged: Bool = false,
        powerWatts: Double = 0,
        adapterWatts: Int? = nil,
        healthPercent: Double = 100,
        cycleCount: Int = 0,
        designCapacityMAh: Int = 0,
        maxCapacityMAh: Int = 0,
        currentCapacityMAh: Int = 0,
        voltageVolts: Double = 0,
        amperageAmps: Double = 0,
        temperatureC: Double? = nil,
        timeRemainingMinutes: Int? = nil
    ) {
        self.hasBattery = hasBattery
        self.chargePercent = chargePercent
        self.isCharging = isCharging
        self.isPluggedIn = isPluggedIn
        self.isFullyCharged = isFullyCharged
        self.powerWatts = powerWatts
        self.adapterWatts = adapterWatts
        self.healthPercent = healthPercent
        self.cycleCount = cycleCount
        self.designCapacityMAh = designCapacityMAh
        self.maxCapacityMAh = maxCapacityMAh
        self.currentCapacityMAh = currentCapacityMAh
        self.voltageVolts = voltageVolts
        self.amperageAmps = amperageAmps
        self.temperatureC = temperatureC
        self.timeRemainingMinutes = timeRemainingMinutes
    }
}

// MARK: - Power

public enum PowerSensorCategory: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case dcIn
    case cpu
    case gpu
    case memory
    case battery
    case other

    public var id: String { rawValue }

    public var labelKey: L10nKey {
        switch self {
        case .system: return .powerCatSystem
        case .dcIn: return .powerCatDCIn
        case .cpu: return .powerCatCPU
        case .gpu: return .powerCatGPU
        case .memory: return .powerCatMemory
        case .battery: return .powerCatBattery
        case .other: return .powerCatOther
        }
    }
}

public struct PowerSensorReading: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let key: String
    public let displayName: String
    public let category: PowerSensorCategory
    public let watts: Double

    public init(
        id: String,
        key: String,
        displayName: String,
        category: PowerSensorCategory,
        watts: Double
    ) {
        self.id = id
        self.key = key
        self.displayName = displayName
        self.category = category
        self.watts = watts
    }
}

public struct PowerSnapshot: Codable, Sendable {
    public var systemTotalWatts: Double?
    public var dcInWatts: Double?
    public var batteryWatts: Double
    public var isFromBatteryFallback: Bool
    public var isCharging: Bool
    public var isPluggedIn: Bool
    public var adapterWatts: Int?
    public var sensors: [PowerSensorReading]

    public var headlineWatts: Double? {
        if let systemTotalWatts {
            return systemTotalWatts
        }
        if abs(batteryWatts) > 0.05 {
            return abs(batteryWatts)
        }
        return dcInWatts
    }

    public var groupedSensors: [(category: PowerSensorCategory, readings: [PowerSensorReading])] {
        PowerSensorCategory.allCases.compactMap { category in
            let list = sensors
                .filter { $0.category == category }
                .sorted { $0.watts > $1.watts }
            return list.isEmpty ? nil : (category, list)
        }
    }

    public init(
        systemTotalWatts: Double? = nil,
        dcInWatts: Double? = nil,
        batteryWatts: Double = 0,
        isFromBatteryFallback: Bool = false,
        isCharging: Bool = false,
        isPluggedIn: Bool = false,
        adapterWatts: Int? = nil,
        sensors: [PowerSensorReading] = []
    ) {
        self.systemTotalWatts = systemTotalWatts
        self.dcInWatts = dcInWatts
        self.batteryWatts = batteryWatts
        self.isFromBatteryFallback = isFromBatteryFallback
        self.isCharging = isCharging
        self.isPluggedIn = isPluggedIn
        self.adapterWatts = adapterWatts
        self.sensors = sensors
    }
}

// MARK: - Network

public struct NetworkSnapshot: Codable, Sendable {
    public var downloadBytesPerSec: Double
    public var uploadBytesPerSec: Double
    public var sessionDownloadBytes: UInt64
    public var sessionUploadBytes: UInt64
    public var primaryInterface: String
    public var isWiFi: Bool
    public var wifiSSID: String?
    public var wifiRSSI: Int?
    public var localIPv4: String?
    public var publicIP: String?

    public init(
        downloadBytesPerSec: Double = 0,
        uploadBytesPerSec: Double = 0,
        sessionDownloadBytes: UInt64 = 0,
        sessionUploadBytes: UInt64 = 0,
        primaryInterface: String = "en0",
        isWiFi: Bool = false,
        wifiSSID: String? = nil,
        wifiRSSI: Int? = nil,
        localIPv4: String? = nil,
        publicIP: String? = nil
    ) {
        self.downloadBytesPerSec = downloadBytesPerSec
        self.uploadBytesPerSec = uploadBytesPerSec
        self.sessionDownloadBytes = sessionDownloadBytes
        self.sessionUploadBytes = sessionUploadBytes
        self.primaryInterface = primaryInterface
        self.isWiFi = isWiFi
        self.wifiSSID = wifiSSID
        self.wifiRSSI = wifiRSSI
        self.localIPv4 = localIPv4
        self.publicIP = publicIP
    }
}

// MARK: - Disk

public struct VolumeInfo: Identifiable, Codable, Sendable {
    public let id: String
    public var name: String
    public var mountPath: String
    public var totalBytes: UInt64
    public var freeBytes: UInt64
    public var purgeableBytes: UInt64
    public var isInternal: Bool

    public var usedBytes: UInt64 {
        guard totalBytes > freeBytes + purgeableBytes else {
            return totalBytes > freeBytes ? totalBytes - freeBytes : 0
        }
        return totalBytes - freeBytes - purgeableBytes
    }

    public var usedPercent: Double {
        guard totalBytes > 0 else { return 0 }
        return min(100, max(0, Double(usedBytes) / Double(totalBytes) * 100.0))
    }

    public init(
        id: String,
        name: String,
        mountPath: String,
        totalBytes: UInt64,
        freeBytes: UInt64,
        purgeableBytes: UInt64,
        isInternal: Bool
    ) {
        self.id = id
        self.name = name
        self.mountPath = mountPath
        self.totalBytes = totalBytes
        self.freeBytes = freeBytes
        self.purgeableBytes = purgeableBytes
        self.isInternal = isInternal
    }
}

public struct DiskSnapshot: Codable, Sendable {
    public var volumes: [VolumeInfo]
    public var readBytesPerSec: Double
    public var writeBytesPerSec: Double
    public var ssdTemperatureC: Double?

    public var primaryVolume: VolumeInfo? {
        volumes.first(where: { $0.mountPath == "/" }) ?? volumes.first
    }

    public init(
        volumes: [VolumeInfo] = [],
        readBytesPerSec: Double = 0,
        writeBytesPerSec: Double = 0,
        ssdTemperatureC: Double? = nil
    ) {
        self.volumes = volumes
        self.readBytesPerSec = readBytesPerSec
        self.writeBytesPerSec = writeBytesPerSec
        self.ssdTemperatureC = ssdTemperatureC
    }
}

// MARK: - Unified System Snapshot

public struct SystemSnapshot: Codable, Sendable {
    public var timestamp: Date
    public var thermal: ThermalSnapshot
    public var cpu: CPUSnapshot
    public var memory: MemorySnapshot
    public var gpu: GPUSnapshot
    public var fan: FanSnapshot
    public var battery: BatterySnapshot
    public var power: PowerSnapshot
    public var network: NetworkSnapshot
    public var disk: DiskSnapshot

    public init(
        timestamp: Date = Date(),
        thermal: ThermalSnapshot = ThermalSnapshot(),
        cpu: CPUSnapshot = CPUSnapshot(),
        memory: MemorySnapshot = MemorySnapshot(),
        gpu: GPUSnapshot = GPUSnapshot(),
        fan: FanSnapshot = FanSnapshot(),
        battery: BatterySnapshot = BatterySnapshot(),
        power: PowerSnapshot = PowerSnapshot(),
        network: NetworkSnapshot = NetworkSnapshot(),
        disk: DiskSnapshot = DiskSnapshot()
    ) {
        self.timestamp = timestamp
        self.thermal = thermal
        self.cpu = cpu
        self.memory = memory
        self.gpu = gpu
        self.fan = fan
        self.battery = battery
        self.power = power
        self.network = network
        self.disk = disk
    }
}
