import Foundation
import Combine
@preconcurrency import UserNotifications

/// Spaces out process listings while the popup, the only place that shows them, is closed.
struct ProcessListSchedule {
    static let backgroundInterval: TimeInterval = 10
    private var lastListing: TimeInterval?

    /// Whether the poll at `now` should list processes. If so, the next interval starts here.
    mutating func isDue(at now: TimeInterval, popupVisible: Bool) -> Bool {
        if !popupVisible, let lastListing, now - lastListing < Self.backgroundInterval {
            return false
        }
        lastListing = now
        return true
    }
}

@MainActor
public final class TelemetryEngine: ObservableObject {
    @Published public private(set) var snapshot = SystemSnapshot()
    @Published public private(set) var thermalHistory: [Double] = []
    @Published public private(set) var cpuHistory: [Double] = []
    @Published public private(set) var memoryHistory: [Double] = []
    @Published public private(set) var gpuHistory: [Double] = []
    @Published public private(set) var batteryWattsHistory: [Double] = []
    @Published public private(set) var powerHistory: [Double] = []
    @Published public private(set) var netDownHistory: [Double] = []
    @Published public private(set) var netUpHistory: [Double] = []
    @Published public private(set) var diskReadHistory: [Double] = []
    @Published public private(set) var diskWriteHistory: [Double] = []
    @Published public var isFetchingPublicIP = false

    /// Set while the popup is open. While it is closed, polls skip what only the popup shows.
    public var isPopupVisible = false {
        didSet {
            if isPopupVisible && !oldValue {
                pollOnce()
            }
        }
    }

    public let systemInfo: SystemInfo
    public let settings: AppSettings

    private let thermalCollector: ThermalCollector
    private let cpuCollector = CPUCollector()
    private let memoryCollector = MemoryCollector()
    private let gpuCollector = GPUCollector()
    private let batteryCollector = BatteryCollector()
    private let powerCollector = PowerCollector()
    private let networkCollector = NetworkCollector()
    private let diskCollector = DiskCollector()
    private let fanController = FanController.shared

    private var thermalBuf = RingBuffer<Double>(capacity: 60)
    private var cpuBuf = RingBuffer<Double>(capacity: 60)
    private var memoryBuf = RingBuffer<Double>(capacity: 60)
    private var gpuBuf = RingBuffer<Double>(capacity: 60)
    private var batteryWattsBuf = RingBuffer<Double>(capacity: 60)
    private var powerBuf = RingBuffer<Double>(capacity: 60)
    private var netDownBuf = RingBuffer<Double>(capacity: 60)
    private var netUpBuf = RingBuffer<Double>(capacity: 60)
    private var diskReadBuf = RingBuffer<Double>(capacity: 60)
    private var diskWriteBuf = RingBuffer<Double>(capacity: 60)

    /// The popup can open right before or after a tick. Network and disk rates read as zero when two
    /// polls are 0.1 s apart or less, so the later one waits until this much time has passed.
    private static let minimumPollGap: TimeInterval = 0.25

    private let pollQueue = DispatchQueue(label: "com.macstats.telemetry", qos: .utility)
    private var timer: DispatchSourceTimer?
    private var cancellables = Set<AnyCancellable>()
    private var lastAlertDate: Date?
    private var isRunning = false
    private var lastPollUptime: TimeInterval?
    private var processListSchedule = ProcessListSchedule()

    public init(settings: AppSettings, thermalCollector: ThermalCollector = ThermalCollector()) {
        self.settings = settings
        self.thermalCollector = thermalCollector
        self.systemInfo = SystemInfo.current

        settings.$refreshInterval
            .dropFirst()
            .removeDuplicates()
            .sink { [weak self] interval in
                self?.restartTimer(interval: interval)
            }
            .store(in: &cancellables)
    }

    public func start() {
        guard !isRunning else { return }
        isRunning = true
        pollOnce()
        restartTimer(interval: settings.refreshInterval)
    }

    public func stop() {
        isRunning = false
        timer?.cancel()
        timer = nil
    }

    private func restartTimer(interval: Double) {
        guard isRunning else { return }
        timer?.cancel()
        let clamped = max(1.0, min(10.0, interval))
        let newTimer = DispatchSource.makeTimerSource(queue: pollQueue)
        newTimer.schedule(deadline: .now() + clamped, repeating: clamped, leeway: .milliseconds(150))
        newTimer.setEventHandler { [weak self] in
            self?.performPollOnQueue()
        }
        newTimer.resume()
        timer = newTimer
    }

    public func pollOnce() {
        pollQueue.async { [weak self] in
            self?.performPollOnQueue()
        }
    }

    nonisolated private func performPollOnQueue() {
        // Capture settings values cleanly from MainActor
        let semaphore = DispatchSemaphore(value: 0)
        var headlineMode: HeadlineTempMode = .peak
        var enabled = Set<MetricModule>(MetricModule.allCases)
        var pCores = 4
        var eCores = 4
        var computeSensorsOnly = false
        var includeProcesses = true
        var pause: TimeInterval = 0

        DispatchQueue.main.async { [weak self] in
            if let self {
                let now = ProcessInfo.processInfo.systemUptime
                headlineMode = self.settings.headlineTempMode
                enabled = self.settings.enabledModules
                pCores = self.systemInfo.performanceCores
                eCores = self.systemInfo.efficiencyCores
                computeSensorsOnly = !self.isPopupVisible
                includeProcesses = self.processListSchedule.isDue(at: now, popupVisible: self.isPopupVisible)
                if let lastPoll = self.lastPollUptime {
                    pause = Self.minimumPollGap - (now - lastPoll)
                }
            }
            semaphore.signal()
        }
        _ = semaphore.wait(timeout: .now() + 0.5)
        if pause > 0 {
            Thread.sleep(forTimeInterval: pause)
        }

        let collected = Self.collectSync(
            enabled: enabled,
            headlineMode: headlineMode,
            pCores: pCores,
            eCores: eCores,
            computeSensorsOnly: computeSensorsOnly,
            includeProcesses: includeProcesses,
            thermalCollector: thermalCollector,
            cpuCollector: cpuCollector,
            memoryCollector: memoryCollector,
            gpuCollector: gpuCollector,
            fanController: fanController,
            batteryCollector: batteryCollector,
            powerCollector: powerCollector,
            networkCollector: networkCollector,
            diskCollector: diskCollector
        )

        DispatchQueue.main.async { [weak self] in
            self?.applySnapshot(collected)
        }
    }

    nonisolated private static func collectSync(
        enabled: Set<MetricModule>,
        headlineMode: HeadlineTempMode,
        pCores: Int,
        eCores: Int,
        computeSensorsOnly: Bool = false,
        includeProcesses: Bool = true,
        thermalCollector: ThermalCollector,
        cpuCollector: CPUCollector,
        memoryCollector: MemoryCollector,
        gpuCollector: GPUCollector,
        fanController: FanController,
        batteryCollector: BatteryCollector,
        powerCollector: PowerCollector,
        networkCollector: NetworkCollector,
        diskCollector: DiskCollector
    ) -> SystemSnapshot {
        let battery = (enabled.contains(.battery) || enabled.contains(.thermal) || enabled.contains(.power))
            ? batteryCollector.collect()
            : BatterySnapshot(hasBattery: SystemInfo.current.hasBattery)

        let power = enabled.contains(.power)
            ? powerCollector.collect(battery: battery)
            : PowerSnapshot()

        let thermal = (enabled.contains(.thermal) || enabled.contains(.gpu) || enabled.contains(.disk))
            ? thermalCollector.collect(
                headlineMode: headlineMode,
                batteryTempC: battery.temperatureC,
                computeOnly: computeSensorsOnly
            )
            : ThermalSnapshot()

        let needProcesses = enabled.contains(.cpu) || enabled.contains(.memory)
        let cpuResult = needProcesses
            ? cpuCollector.collect(
                performanceCoreCount: pCores,
                efficiencyCoreCount: eCores,
                includeProcesses: includeProcesses
            )
            : (CPUSnapshot(), [ProcessMetric]())

        let memory = enabled.contains(.memory)
            ? memoryCollector.collect(processes: cpuResult.1)
            : MemorySnapshot(totalBytes: ProcessInfo.processInfo.physicalMemory)

        let gpu = enabled.contains(.gpu)
            ? gpuCollector.collect(gpuTempC: thermal.gpuTempC)
            : GPUSnapshot()

        let fan = enabled.contains(.fan)
            ? fanController.collect()
            : FanSnapshot()

        let network = enabled.contains(.network)
            ? networkCollector.collect()
            : NetworkSnapshot()

        let disk = enabled.contains(.disk)
            ? diskCollector.collect(ssdTempC: thermal.ssdTempC)
            : DiskSnapshot()

        return SystemSnapshot(
            timestamp: Date(),
            thermal: thermal,
            cpu: cpuResult.0,
            memory: memory,
            gpu: gpu,
            fan: fan,
            battery: battery,
            power: power,
            network: network,
            disk: disk
        )
    }

    private func applySnapshot(_ newSnapshot: SystemSnapshot) {
        snapshot = newSnapshot
        lastPollUptime = ProcessInfo.processInfo.systemUptime

        if let temp = newSnapshot.thermal.headlineTempC {
            thermalBuf.append(temp)
            thermalHistory = thermalBuf.values
        }
        cpuBuf.append(newSnapshot.cpu.totalPercent)
        cpuHistory = cpuBuf.values

        memoryBuf.append(newSnapshot.memory.usedPercent)
        memoryHistory = memoryBuf.values

        gpuBuf.append(newSnapshot.gpu.deviceUtilization)
        gpuHistory = gpuBuf.values

        batteryWattsBuf.append(abs(newSnapshot.battery.powerWatts))
        batteryWattsHistory = batteryWattsBuf.values

        powerBuf.append(newSnapshot.power.headlineWatts ?? 0)
        powerHistory = powerBuf.values

        netDownBuf.append(newSnapshot.network.downloadBytesPerSec)
        netDownHistory = netDownBuf.values

        netUpBuf.append(newSnapshot.network.uploadBytesPerSec)
        netUpHistory = netUpBuf.values

        diskReadBuf.append(newSnapshot.disk.readBytesPerSec)
        diskReadHistory = diskReadBuf.values

        diskWriteBuf.append(newSnapshot.disk.writeBytesPerSec)
        diskWriteHistory = diskWriteBuf.values

        checkHighTempAlert(tempC: newSnapshot.thermal.headlineTempC)
    }

    public func revealPublicIP() {
        guard !isFetchingPublicIP else { return }
        isFetchingPublicIP = true
        Task { [weak self] in
            let ip = await NetworkCollector.fetchPublicIP()
            guard let self else { return }
            self.networkCollector.setPublicIP(ip)
            var updated = self.snapshot
            updated.network.publicIP = ip
            self.snapshot = updated
            self.isFetchingPublicIP = false
        }
    }

    private func checkHighTempAlert(tempC: Double?) {
        // NEVER call UNUserNotificationCenter outside an .app bundle
        guard Bundle.main.bundlePath.hasSuffix(".app") else { return }
        guard settings.highTempAlertEnabled,
              let tempC,
              tempC >= settings.highTempThresholdC else {
            return
        }

        // 5-minute cooldown between notifications
        if let last = lastAlertDate, Date().timeIntervalSince(last) < 300 {
            return
        }
        lastAlertDate = Date()

        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
            guard granted, let self else { return }
            Task { @MainActor in
                let lang = self.settings.resolvedLanguage
                let unit = self.settings.temperatureUnit
                let content = UNMutableNotificationContent()
                content.title = L10n.string(.alertHighTempTitle, language: lang)
                content.body = L10n.format(
                    .alertHighTempBody,
                    language: lang,
                    MPFormat.temp(tempC, unit: unit),
                    MPFormat.temp(self.settings.highTempThresholdC, unit: unit)
                )
                content.sound = .default
                let request = UNNotificationRequest(
                    identifier: "com.macstats.high-temp",
                    content: content,
                    trigger: nil
                )
                try? await center.add(request)
            }
        }
    }

    /// Synchronous single-shot diagnostic snapshot for `--diagnostics` CLI mode.
    nonisolated public static func runDiagnosticsSnapshot() -> (info: SystemInfo, snapshot: SystemSnapshot) {
        let info = SystemInfo.detect()
        let thermal = ThermalCollector()
        let cpu = CPUCollector()
        let mem = MemoryCollector()
        let gpu = GPUCollector()
        let fan = FanController.shared
        let batt = BatteryCollector()
        let power = PowerCollector()
        let net = NetworkCollector()
        let disk = DiskCollector()

        // Prime delta collectors briefly so rates/CPU% are populated
        _ = cpu.collect(performanceCoreCount: info.performanceCores, efficiencyCoreCount: info.efficiencyCores)
        _ = net.collect()
        _ = disk.collect(ssdTempC: nil)
        Thread.sleep(forTimeInterval: 0.45)

        let snap = collectSync(
            enabled: Set(MetricModule.allCases),
            headlineMode: .peak,
            pCores: info.performanceCores,
            eCores: info.efficiencyCores,
            thermalCollector: thermal,
            cpuCollector: cpu,
            memoryCollector: mem,
            gpuCollector: gpu,
            fanController: fan,
            batteryCollector: batt,
            powerCollector: power,
            networkCollector: net,
            diskCollector: disk
        )
        return (info, snap)
    }
}
