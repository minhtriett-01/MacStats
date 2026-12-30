import Foundation

public enum L10nKey: String, CaseIterable, Sendable {
    // App & General
    case appName
    case tabOverview
    case moduleThermal
    case moduleCPU
    case moduleMemory
    case moduleGPU
    case moduleFan
    case moduleBattery
    case modulePower
    case moduleNetwork
    case moduleDisk
    case settings
    case quit
    case updatedJustNow
    case updatedSecondsAgo
    case noData
    case enabled
    case disabled
    case active
    case copyDiagnostics
    case copied

    // Menu bar styles
    case styleStackedLabel
    case styleIconAndValue
    case styleValueOnly
    case styleValueAndBar
    case styleCompact

    // Thermal & Throttling
    case thermalTitle
    case thermalHeadlinePeak
    case thermalHeadlineAverage
    case thermalPeak
    case thermalAverage
    case thermalPressure
    case thermalNominal
    case thermalFair
    case thermalSerious
    case thermalCritical
    case cpuSpeedLimit
    case schedulerLimit
    case throttlingActive
    case noThrottling
    case sensorBreakdown
    case sensorsDetected
    case noSensorsFound
    case temperatureHistory
    case thermalShowDetails
    case thermalHideDetails
    case thermalSummary

    // Sensor categories
    case sensorCatCPUPerf
    case sensorCatCPUEff
    case sensorCatGPU
    case sensorCatSoC
    case sensorCatSSD
    case sensorCatBattery
    case sensorCatEnclosure
    case sensorCatOther

    // CPU
    case cpuTitle
    case cpuUser
    case cpuSystem
    case cpuIdle
    case cpuPerformanceCores
    case cpuEfficiencyCores
    case cpuAllCores
    case cpuLoadAverage
    case cpuUptime
    case topProcessesCPU
    case cpuHistory

    // Memory
    case memoryTitle
    case memoryPressure
    case memoryPressureNormal
    case memoryPressureWarning
    case memoryPressureCritical
    case memoryApp
    case memoryWired
    case memoryCompressed
    case memoryCached
    case memoryFree
    case memoryUsed
    case memorySwap
    case topProcessesMemory
    case memoryHistory

    // GPU
    case gpuTitle
    case gpuDevice
    case gpuRenderer
    case gpuTiler
    case gpuMemoryInUse
    case gpuMemoryAllocated
    case gpuCores
    case gpuTemperature
    case gpuHistory
    case gpuUnifiedMemory

    // Fan & Cooling
    case fanTitle
    case fanControl
    case fanModeAuto
    case fanModeManual
    case fanPresetAuto
    case fanPresetSilent
    case fanPresetBalanced
    case fanPresetCool
    case fanPresetMax
    case fanTargetRPM
    case fanApply
    case fanResetAuto
    case fanResetAllAuto
    case fanAdminPromptNote
    case fanRange
    case fanManualActiveBanner
    case fanlessTitle
    case fanlessDescription
    case fanlessPassiveBadge
    case fanErrorTitle

    // Battery
    case batteryTitle
    case batteryCharging
    case batteryDischarging
    case batteryFull
    case batteryOnPower
    case batteryOnBattery
    case batteryHealth
    case batteryCycles
    case batteryTemp
    case batteryVoltage
    case batteryCurrent
    case batteryAdapter
    case batteryPowerFlow
    case batteryCapacity
    case batteryTimeLeft
    case batteryTimeToFull
    case batteryDesktopTitle
    case batteryDesktopDesc
    case batteryPowerHistory

    // Power
    case powerTitle
    case powerSystemTotal
    case powerDCIn
    case powerBatteryDraw
    case powerSensors
    case powerHistory
    case powerFallbackBattery
    case powerNoSensors
    case powerCatSystem
    case powerCatDCIn
    case powerCatCPU
    case powerCatGPU
    case powerCatMemory
    case powerCatBattery
    case powerCatOther

    // Network
    case networkTitle
    case networkDownload
    case networkUpload
    case networkWiFi
    case networkEthernet
    case networkLocalIP
    case networkPublicIP
    case networkRevealPublicIP
    case networkLoading
    case networkSessionTotal
    case networkSignal
    case networkInterface
    case networkThroughputHistory

    // Disk
    case diskTitle
    case diskUsed
    case diskPurgeable
    case diskFree
    case diskTotal
    case diskReadRate
    case diskWriteRate
    case diskSSDTemp
    case diskVolumes
    case diskThroughputHistory
    case diskInternal
    case diskExternal

    // Time short units
    case timeHoursShort
    case timeMinutesShort
    case timeDaysShort

    // Settings
    case settingsGeneral
    case settingsMenuBar
    case settingsAlertsCooling
    case settingsDiagnostics
    case settingsSectionAppearance
    case settingsSectionStartup
    case settingsSectionAlerts
    case settingsSectionCooling
    case settingsSectionSystem
    case settingLanguage
    case settingLanguageSystem
    case settingLanguageEN
    case settingLanguageVI
    case settingTempUnit
    case settingRefreshInterval
    case settingAppearance
    case settingAppearanceSystem
    case settingAppearanceLight
    case settingAppearanceDark
    case settingHeadlineTemp
    case settingLaunchAtLogin
    case settingModuleColumn
    case settingShowInMenuBar
    case settingMonitorInBackground
    case settingMenuBarStyle
    case settingReorderHint
    case settingHighTempAlert
    case settingAlertThreshold
    case settingRestoreFansOnQuit
    case settingVisualTheme
    case settingHardwareInfo
    case settingArchitecture
    case settingMacOSVersion
    case settingActiveSensors
    case settingCoolingType
    case coolingPassive
    case coolingActive
    case themeLiquidGlass
    case themeFrostedGlass
    case alertHighTempTitle
    case alertHighTempBody
    case menuOpenOverview
    case menuSwitchLanguage
    case settingsLaunchError
    case aboutTagline
}

public enum L10n {
    private static let en: [L10nKey: String] = [
        .appName: "MacStats",
        .tabOverview: "Overview",
        .moduleThermal: "Thermal",
        .moduleCPU: "CPU",
        .moduleMemory: "Memory",
        .moduleGPU: "GPU",
        .moduleFan: "Fan",
        .moduleBattery: "Battery",
        .modulePower: "Power",
        .moduleNetwork: "Network",
        .moduleDisk: "Disk",
        .settings: "Settings…",
        .quit: "Quit MacStats",
        .updatedJustNow: "Live",
        .updatedSecondsAgo: "Updated %ds ago",
        .noData: "N/A",
        .enabled: "Enabled",
        .disabled: "Disabled",
        .active: "Active",
        .copyDiagnostics: "Copy Diagnostics JSON",
        .copied: "Copied!",

        .styleIconAndValue: "Icon + Value",
        .styleStackedLabel: "Stacked Label",
        .styleValueOnly: "Value Only",
        .styleValueAndBar: "Value + Bar",
        .styleCompact: "Compact",

        .thermalTitle: "Thermal & Sensors",
        .thermalHeadlinePeak: "Peak Temperature",
        .thermalHeadlineAverage: "Average CPU",
        .thermalPeak: "Peak",
        .thermalAverage: "CPU Avg",
        .thermalPressure: "Thermal State",
        .thermalNominal: "Nominal",
        .thermalFair: "Warm",
        .thermalSerious: "Serious",
        .thermalCritical: "Critical",
        .cpuSpeedLimit: "Speed Limit",
        .schedulerLimit: "Scheduler",
        .throttlingActive: "Throttling",
        .noThrottling: "Full Speed",
        .sensorBreakdown: "All Temperature Sensors",
        .sensorsDetected: "%d sensors",
        .noSensorsFound: "No hardware temperature sensors available.",
        .temperatureHistory: "Temperature History",
        .thermalShowDetails: "Show All Sensors (%d)",
        .thermalHideDetails: "Hide Sensor Details",
        .thermalSummary: "Key Temperatures",

        .sensorCatCPUPerf: "CPU Performance Cores",
        .sensorCatCPUEff: "CPU Efficiency Cores",
        .sensorCatGPU: "GPU",
        .sensorCatSoC: "SoC & Logic Board",
        .sensorCatSSD: "Storage / SSD",
        .sensorCatBattery: "Battery",
        .sensorCatEnclosure: "Enclosure & Ambient",
        .sensorCatOther: "Other Sensors",

        .cpuTitle: "CPU Activity",
        .cpuUser: "User",
        .cpuSystem: "System",
        .cpuIdle: "Idle",
        .cpuPerformanceCores: "Performance Cores",
        .cpuEfficiencyCores: "Efficiency Cores",
        .cpuAllCores: "Logical Cores",
        .cpuLoadAverage: "Load Avg",
        .cpuUptime: "Uptime",
        .topProcessesCPU: "Top Processes",
        .cpuHistory: "CPU Usage History",

        .memoryTitle: "Memory",
        .memoryPressure: "Pressure",
        .memoryPressureNormal: "Normal",
        .memoryPressureWarning: "Warning",
        .memoryPressureCritical: "Critical",
        .memoryApp: "App",
        .memoryWired: "Wired",
        .memoryCompressed: "Compressed",
        .memoryCached: "Cached",
        .memoryFree: "Free",
        .memoryUsed: "Used",
        .memorySwap: "Swap Used",
        .topProcessesMemory: "Top Memory Processes",
        .memoryHistory: "Memory History",

        .gpuTitle: "Graphics (GPU)",
        .gpuDevice: "Device",
        .gpuRenderer: "Renderer",
        .gpuTiler: "Tiler",
        .gpuMemoryInUse: "In Use",
        .gpuMemoryAllocated: "Allocated",
        .gpuCores: "Cores",
        .gpuTemperature: "GPU Temp",
        .gpuHistory: "GPU Utilization History",
        .gpuUnifiedMemory: "GPU Memory",

        .fanTitle: "Fan & Cooling",
        .fanControl: "Fan Speed Control",
        .fanModeAuto: "System Auto",
        .fanModeManual: "Manual",
        .fanPresetAuto: "Auto",
        .fanPresetSilent: "Silent",
        .fanPresetBalanced: "Balanced",
        .fanPresetCool: "Cool",
        .fanPresetMax: "Max",
        .fanTargetRPM: "Target Speed",
        .fanApply: "Apply",
        .fanResetAuto: "Reset Auto",
        .fanResetAllAuto: "Reset All to Auto",
        .fanAdminPromptNote: "Changing fan speed requires administrator permission via macOS dialog.",
        .fanRange: "Safe Range",
        .fanManualActiveBanner: "Manual fan override active",
        .fanlessTitle: "Fanless Passive Cooling",
        .fanlessDescription: "This Mac cools silently without mechanical fans. Heat dissipates naturally through the aluminum enclosure.",
        .fanlessPassiveBadge: "Silent · 0 Fans",
        .fanErrorTitle: "Fan Control Notice",

        .batteryTitle: "Battery",
        .batteryCharging: "Charging",
        .batteryDischarging: "On Battery",
        .batteryFull: "Fully Charged",
        .batteryOnPower: "Power Adapter",
        .batteryOnBattery: "Battery Power",
        .batteryHealth: "Health",
        .batteryCycles: "Cycle Count",
        .batteryTemp: "Temperature",
        .batteryVoltage: "Voltage",
        .batteryCurrent: "Current",
        .batteryAdapter: "Adapter",
        .batteryPowerFlow: "Power Draw",
        .batteryCapacity: "Capacity",
        .batteryTimeLeft: "Remaining",
        .batteryTimeToFull: "To Full",
        .batteryDesktopTitle: "Desktop AC Power",
        .batteryDesktopDesc: "This Mac does not use an internal battery and runs directly from AC power.",
        .batteryPowerHistory: "Power History (W)",

        .powerTitle: "Power & Energy",
        .powerSystemTotal: "System Total",
        .powerDCIn: "DC In / Adapter",
        .powerBatteryDraw: "Battery Draw",
        .powerSensors: "Power Sensors",
        .powerHistory: "Power History (W)",
        .powerFallbackBattery: "Using battery draw (SMC power sensors unavailable)",
        .powerNoSensors: "No SMC power sensors reported on this Mac.",
        .powerCatSystem: "System",
        .powerCatDCIn: "DC In / Adapter",
        .powerCatCPU: "CPU",
        .powerCatGPU: "GPU",
        .powerCatMemory: "Memory",
        .powerCatBattery: "Battery",
        .powerCatOther: "Other",

        .networkTitle: "Network",
        .networkDownload: "Download",
        .networkUpload: "Upload",
        .networkWiFi: "Wi-Fi",
        .networkEthernet: "Ethernet",
        .networkLocalIP: "Local IP",
        .networkPublicIP: "Public IP",
        .networkRevealPublicIP: "Check",
        .networkLoading: "Loading…",
        .networkSessionTotal: "Session Total",
        .networkSignal: "Signal",
        .networkInterface: "Interface",
        .networkThroughputHistory: "Throughput History",

        .diskTitle: "Storage & Disk",
        .diskUsed: "Used",
        .diskPurgeable: "Purgeable",
        .diskFree: "Available",
        .diskTotal: "Total",
        .diskReadRate: "Read",
        .diskWriteRate: "Write",
        .diskSSDTemp: "SSD Temp",
        .diskVolumes: "Mounted Volumes",
        .diskThroughputHistory: "Read / Write History",
        .diskInternal: "Internal",
        .diskExternal: "External",

        .timeHoursShort: "h",
        .timeMinutesShort: "m",
        .timeDaysShort: "d",

        .settingsGeneral: "General",
        .settingsMenuBar: "Menu Bar",
        .settingsAlertsCooling: "Alerts & Cooling",
        .settingsDiagnostics: "About & Diagnostics",
        .settingsSectionAppearance: "Interface",
        .settingsSectionStartup: "Startup",
        .settingsSectionAlerts: "Thermal Alerts",
        .settingsSectionCooling: "Cooling Safety",
        .settingsSectionSystem: "System Information",
        .settingLanguage: "Language",
        .settingLanguageSystem: "Follow System",
        .settingLanguageEN: "English",
        .settingLanguageVI: "Tiếng Việt",
        .settingTempUnit: "Temperature Unit",
        .settingRefreshInterval: "Refresh Interval",
        .settingAppearance: "Appearance",
        .settingAppearanceSystem: "System",
        .settingAppearanceLight: "Light",
        .settingAppearanceDark: "Dark",
        .settingHeadlineTemp: "Menu Bar Temp Source",
        .settingLaunchAtLogin: "Launch at Login",
        .settingModuleColumn: "Module",
        .settingShowInMenuBar: "Menu Bar",
        .settingMonitorInBackground: "Monitor",
        .settingMenuBarStyle: "Style",
        .settingReorderHint: "Tip: Hold ⌘ (Command) and drag icons on the macOS menu bar to reorder them freely.",
        .settingHighTempAlert: "High temperature notification",
        .settingAlertThreshold: "Alert threshold",
        .settingRestoreFansOnQuit: "Restore fans to System Auto on quit",
        .settingVisualTheme: "Visual Style",
        .settingHardwareInfo: "Hardware",
        .settingArchitecture: "Architecture",
        .settingMacOSVersion: "macOS Version",
        .settingActiveSensors: "Detected Sensors",
        .settingCoolingType: "Cooling",
        .coolingPassive: "Fanless (Passive)",
        .coolingActive: "%d fan(s)",
        .themeLiquidGlass: "Liquid Glass (macOS 26+)",
        .themeFrostedGlass: "Native Frosted Glass",
        .alertHighTempTitle: "High Temperature Warning",
        .alertHighTempBody: "System temperature reached %@ (threshold: %@).",
        .menuOpenOverview: "Open Dashboard",
        .menuSwitchLanguage: "Switch to Tiếng Việt",
        .settingsLaunchError: "Could not update Launch at Login: %@",
        .aboutTagline: "Unified system & thermal monitor for macOS"
    ]

    private static let vi: [L10nKey: String] = [
        .appName: "MacStats",
        .tabOverview: "Tổng quan",
        .moduleThermal: "Nhiệt độ",
        .moduleCPU: "CPU",
        .moduleMemory: "RAM",
        .moduleGPU: "GPU",
        .moduleFan: "Quạt",
        .moduleBattery: "Pin",
        .modulePower: "Công suất",
        .moduleNetwork: "Mạng",
        .moduleDisk: "Ổ đĩa",
        .settings: "Cài đặt…",
        .quit: "Thoát MacStats",
        .updatedJustNow: "Trực tiếp",
        .updatedSecondsAgo: "Cập nhật %d giây trước",
        .noData: "N/A",
        .enabled: "Đang bật",
        .disabled: "Đang tắt",
        .active: "Hoạt động",
        .copyDiagnostics: "Sao chép JSON chẩn đoán",
        .copied: "Đã chép!",

        .styleIconAndValue: "Biểu tượng + Số",
        .styleStackedLabel: "Nhãn xếp chồng",
        .styleValueOnly: "Chỉ số",
        .styleValueAndBar: "Số + Thanh đo",
        .styleCompact: "Thu gọn",

        .thermalTitle: "Nhiệt độ & Cảm biến",
        .thermalHeadlinePeak: "Nhiệt cao nhất",
        .thermalHeadlineAverage: "Trung bình CPU",
        .thermalPeak: "Cao nhất",
        .thermalAverage: "TB CPU",
        .thermalPressure: "Trạng thái nhiệt",
        .thermalNominal: "Mát mẻ",
        .thermalFair: "Hơi ấm",
        .thermalSerious: "Nóng",
        .thermalCritical: "Quá nhiệt",
        .cpuSpeedLimit: "Giới hạn xung",
        .schedulerLimit: "Lập lịch",
        .throttlingActive: "Đang hạ xung",
        .noThrottling: "Đủ hiệu năng",
        .sensorBreakdown: "Tất cả cảm biến nhiệt",
        .sensorsDetected: "%d cảm biến",
        .noSensorsFound: "Không tìm thấy cảm biến nhiệt độ phần cứng.",
        .temperatureHistory: "Biểu đồ nhiệt độ",
        .thermalShowDetails: "Xem chi tiết cảm biến (%d)",
        .thermalHideDetails: "Thu gọn chi tiết cảm biến",
        .thermalSummary: "Nhiệt độ chính",

        .sensorCatCPUPerf: "Nhân hiệu năng (P-Core)",
        .sensorCatCPUEff: "Nhân tiết kiệm (E-Core)",
        .sensorCatGPU: "Đồ họa (GPU)",
        .sensorCatSoC: "Chip SoC & Bo mạch",
        .sensorCatSSD: "Ổ cứng / SSD",
        .sensorCatBattery: "Pin",
        .sensorCatEnclosure: "Vỏ máy & Môi trường",
        .sensorCatOther: "Cảm biến khác",

        .cpuTitle: "Hoạt động CPU",
        .cpuUser: "Ứng dụng",
        .cpuSystem: "Hệ thống",
        .cpuIdle: "Rảnh",
        .cpuPerformanceCores: "Nhân hiệu năng (P)",
        .cpuEfficiencyCores: "Nhân tiết kiệm (E)",
        .cpuAllCores: "Tổng số luồng",
        .cpuLoadAverage: "Tải TB",
        .cpuUptime: "Đã chạy",
        .topProcessesCPU: "Ứng dụng dùng nhiều CPU",
        .cpuHistory: "Lịch sử CPU",

        .memoryTitle: "Bộ nhớ (RAM)",
        .memoryPressure: "Áp lực",
        .memoryPressureNormal: "Ổn định",
        .memoryPressureWarning: "Cảnh báo",
        .memoryPressureCritical: "Căng thẳng",
        .memoryApp: "Ứng dụng",
        .memoryWired: "Hệ thống",
        .memoryCompressed: "Đã nén",
        .memoryCached: "Đệm",
        .memoryFree: "Trống",
        .memoryUsed: "Đang dùng",
        .memorySwap: "Bộ nhớ Swap",
        .topProcessesMemory: "Ứng dụng dùng nhiều RAM",
        .memoryHistory: "Lịch sử RAM",

        .gpuTitle: "Đồ họa (GPU)",
        .gpuDevice: "Tổng thể",
        .gpuRenderer: "Dựng hình",
        .gpuTiler: "Xử lý Tiler",
        .gpuMemoryInUse: "Đang dùng",
        .gpuMemoryAllocated: "Đã cấp phát",
        .gpuCores: "Số nhân",
        .gpuTemperature: "Nhiệt GPU",
        .gpuHistory: "Lịch sử GPU",
        .gpuUnifiedMemory: "Bộ nhớ GPU",

        .fanTitle: "Quạt & Tản nhiệt",
        .fanControl: "Điều chỉnh tốc độ quạt",
        .fanModeAuto: "Tự động",
        .fanModeManual: "Thủ công",
        .fanPresetAuto: "Tự động",
        .fanPresetSilent: "Yên tĩnh",
        .fanPresetBalanced: "Cân bằng",
        .fanPresetCool: "Mát",
        .fanPresetMax: "Tối đa",
        .fanTargetRPM: "Tốc độ mục tiêu",
        .fanApply: "Áp dụng",
        .fanResetAuto: "Về tự động",
        .fanResetAllAuto: "Đưa tất cả về Tự động",
        .fanAdminPromptNote: "Chỉnh tốc độ quạt cần xác nhận quyền quản trị (Admin) qua hộp thoại macOS.",
        .fanRange: "Ngưỡng an toàn",
        .fanManualActiveBanner: "Đang chỉnh quạt thủ công",
        .fanlessTitle: "Tản nhiệt thụ động không quạt",
        .fanlessDescription: "Máy Mac này không dùng quạt cơ học mà tản nhiệt êm ái qua khung nhôm nguyên khối.",
        .fanlessPassiveBadge: "Yên tĩnh · 0 Quạt",
        .fanErrorTitle: "Thông báo điều khiển quạt",

        .batteryTitle: "Pin",
        .batteryCharging: "Đang sạc",
        .batteryDischarging: "Dùng pin",
        .batteryFull: "Đã sạc đầy",
        .batteryOnPower: "Cắm sạc",
        .batteryOnBattery: "Dùng pin",
        .batteryHealth: "Độ chai / Sức khỏe",
        .batteryCycles: "Chu kỳ sạc",
        .batteryTemp: "Nhiệt độ",
        .batteryVoltage: "Điện áp",
        .batteryCurrent: "Dòng điện",
        .batteryAdapter: "Củ sạc",
        .batteryPowerFlow: "Công suất",
        .batteryCapacity: "Dung lượng",
        .batteryTimeLeft: "Còn lại",
        .batteryTimeToFull: "Đầy sau",
        .batteryDesktopTitle: "Nguồn điện trực tiếp (AC)",
        .batteryDesktopDesc: "Máy Mac này không có pin trong, sử dụng trực tiếp nguồn điện AC.",
        .batteryPowerHistory: "Biểu đồ công suất (W)",

        .powerTitle: "Công suất & Điện năng",
        .powerSystemTotal: "Tổng hệ thống",
        .powerDCIn: "Nguồn vào / Sạc",
        .powerBatteryDraw: "Dòng pin",
        .powerSensors: "Cảm biến công suất",
        .powerHistory: "Biểu đồ công suất (W)",
        .powerFallbackBattery: "Đang dùng công suất pin (không có cảm biến SMC)",
        .powerNoSensors: "Máy Mac này không báo cảm biến công suất SMC.",
        .powerCatSystem: "Hệ thống",
        .powerCatDCIn: "Nguồn vào / Sạc",
        .powerCatCPU: "CPU",
        .powerCatGPU: "GPU",
        .powerCatMemory: "Bộ nhớ",
        .powerCatBattery: "Pin",
        .powerCatOther: "Khác",

        .networkTitle: "Mạng",
        .networkDownload: "Tải xuống",
        .networkUpload: "Tải lên",
        .networkWiFi: "Wi-Fi",
        .networkEthernet: "Ethernet",
        .networkLocalIP: "IP nội bộ",
        .networkPublicIP: "IP công cộng",
        .networkRevealPublicIP: "Xem",
        .networkLoading: "Đang tải…",
        .networkSessionTotal: "Tổng phiên này",
        .networkSignal: "Tín hiệu",
        .networkInterface: "Giao diện",
        .networkThroughputHistory: "Biểu đồ tốc độ mạng",

        .diskTitle: "Ổ đĩa & Lưu trữ",
        .diskUsed: "Đã dùng",
        .diskPurgeable: "Có thể xóa",
        .diskFree: "Còn trống",
        .diskTotal: "Tổng dung lượng",
        .diskReadRate: "Đọc",
        .diskWriteRate: "Ghi",
        .diskSSDTemp: "Nhiệt SSD",
        .diskVolumes: "Phân vùng đang gắn",
        .diskThroughputHistory: "Biểu đồ đọc / ghi",
        .diskInternal: "Nội bộ",
        .diskExternal: "Gắn ngoài",

        .timeHoursShort: "g",
        .timeMinutesShort: "p",
        .timeDaysShort: "n",

        .settingsGeneral: "Cài đặt chung",
        .settingsMenuBar: "Thanh Menu Bar",
        .settingsAlertsCooling: "Cảnh báo & Tản nhiệt",
        .settingsDiagnostics: "Thông tin & Chẩn đoán",
        .settingsSectionAppearance: "Giao diện",
        .settingsSectionStartup: "Khởi động",
        .settingsSectionAlerts: "Cảnh báo nhiệt độ",
        .settingsSectionCooling: "An toàn tản nhiệt",
        .settingsSectionSystem: "Thông tin hệ thống",
        .settingLanguage: "Ngôn ngữ",
        .settingLanguageSystem: "Theo hệ thống",
        .settingLanguageEN: "English",
        .settingLanguageVI: "Tiếng Việt",
        .settingTempUnit: "Đơn vị nhiệt độ",
        .settingRefreshInterval: "Tần suất cập nhật",
        .settingAppearance: "Giao diện",
        .settingAppearanceSystem: "Theo hệ thống",
        .settingAppearanceLight: "Sáng",
        .settingAppearanceDark: "Tối",
        .settingHeadlineTemp: "Chỉ số nhiệt trên Menu Bar",
        .settingLaunchAtLogin: "Tự mở khi đăng nhập",
        .settingModuleColumn: "Mô-đun",
        .settingShowInMenuBar: "Menu Bar",
        .settingMonitorInBackground: "Theo dõi",
        .settingMenuBarStyle: "Kiểu",
        .settingReorderHint: "Mẹo: Giữ phím ⌘ (Command) rồi kéo thả các biểu tượng trên thanh Menu Bar để sắp xếp tùy ý.",
        .settingHighTempAlert: "Cảnh báo khi máy quá nóng",
        .settingAlertThreshold: "Ngưỡng cảnh báo",
        .settingRestoreFansOnQuit: "Tự trả quạt về Tự động khi thoát app",
        .settingVisualTheme: "Phong cách hiển thị",
        .settingHardwareInfo: "Phần cứng",
        .settingArchitecture: "Kiến trúc",
        .settingMacOSVersion: "Phiên bản macOS",
        .settingActiveSensors: "Cảm biến nhận diện",
        .settingCoolingType: "Tản nhiệt",
        .coolingPassive: "Không quạt (Thụ động)",
        .coolingActive: "%d quạt",
        .themeLiquidGlass: "Liquid Glass (macOS 26+)",
        .themeFrostedGlass: "Kính mờ macOS",
        .alertHighTempTitle: "Cảnh báo nhiệt độ cao",
        .alertHighTempBody: "Nhiệt độ hệ thống đã chạm %@ (ngưỡng: %@).",
        .menuOpenOverview: "Mở bảng điều khiển",
        .menuSwitchLanguage: "Switch to English",
        .settingsLaunchError: "Không thể cập nhật tự khởi động: %@",
        .aboutTagline: "Giám sát hệ thống & nhiệt độ hiện đại cho macOS"
    ]

    public static func string(_ key: L10nKey, language: ResolvedLanguage) -> String {
        switch language {
        case .en:
            return en[key] ?? key.rawValue
        case .vi:
            return vi[key] ?? en[key] ?? key.rawValue
        }
    }

    public static func format(_ key: L10nKey, language: ResolvedLanguage, _ args: CVarArg...) -> String {
        let template = string(key, language: language)
        return String(format: template, arguments: args)
    }
}
