import Foundation
import IOKit

public struct SystemInfo: Codable, Sendable {
    public let modelIdentifier: String
    public let chipName: String
    public let architecture: String
    public let macOSVersion: String
    public let macOSMarketingName: String
    public let logicalCores: Int
    public let performanceCores: Int
    public let efficiencyCores: Int
    public let totalMemoryBytes: UInt64
    public let hasBattery: Bool
    public let fanCount: Int
    public let isTahoeLiquidGlass: Bool

    public static let current: SystemInfo = detect()

    public static func detect() -> SystemInfo {
        let model = sysctlString("hw.model") ?? "Mac"
        let chip = sysctlString("machdep.cpu.brand_string") ?? "Apple Silicon"
        #if arch(arm64)
        let arch = "arm64 (Apple Silicon)"
        #else
        let arch = "x86_64 (Intel)"
        #endif

        let os = ProcessInfo.processInfo.operatingSystemVersion
        let versionStr = "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
        let marketing: String
        switch os.majorVersion {
        case 27...: marketing = "macOS \(os.majorVersion)"
        case 26: marketing = "macOS Tahoe"
        case 15: marketing = "macOS Sequoia"
        case 14: marketing = "macOS Sonoma"
        case 13: marketing = "macOS Ventura"
        default: marketing = "macOS"
        }

        let logical = sysctlInt("hw.logicalcpu") ?? ProcessInfo.processInfo.processorCount
        let pCores = sysctlInt("hw.perflevel0.logicalcpu") ?? logical
        let eCores = sysctlInt("hw.perflevel1.logicalcpu") ?? 0
        let mem = ProcessInfo.processInfo.physicalMemory

        let hasBatt = detectHasBattery()
        let fans = FanController.shared.readFanCount()
        let isTahoe = os.majorVersion >= 26

        return SystemInfo(
            modelIdentifier: model,
            chipName: chip,
            architecture: arch,
            macOSVersion: versionStr,
            macOSMarketingName: marketing,
            logicalCores: logical,
            performanceCores: pCores,
            efficiencyCores: eCores,
            totalMemoryBytes: mem,
            hasBattery: hasBatt,
            fanCount: fans,
            isTahoeLiquidGlass: isTahoe
        )
    }

    private static func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
        var buf = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buf, &size, nil, 0) == 0 else { return nil }
        return String(cString: buf)
    }

    private static func sysctlInt(_ name: String) -> Int? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return Int(value)
    }

    private static func detectHasBattery() -> Bool {
        let matching = IOServiceMatching("AppleSmartBattery")
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        if service != IO_OBJECT_NULL {
            IOObjectRelease(service)
            return true
        }
        return false
    }
}
