import Foundation
import IOKit
import AppKit

public enum FanControlError: LocalizedError, Sendable {
    case invalidFanIndex
    case fanNotFound
    case unsupportedKeyFormat
    case privilegeDenied
    case writeFailed(Int32)
    case helperUnavailable
    case scriptError(String)

    public var errorDescription: String? {
        switch self {
        case .invalidFanIndex: return "Invalid fan index."
        case .fanNotFound: return "Fan not found on this Mac."
        case .unsupportedKeyFormat: return "Unsupported SMC fan key format."
        case .privilegeDenied: return "Administrator permission was cancelled or denied."
        case .writeFailed(let code): return "SMC write failed (code \(code))."
        case .helperUnavailable: return "App executable path unavailable."
        case .scriptError(let msg): return msg
        }
    }
}

public final class FanController: @unchecked Sendable {
    public static let shared = FanController()

    private let smc = SMCClient.shared
    private let stateLock = NSLock()
    private var _hasActiveManualOverride = false

    public var hasActiveManualOverride: Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _hasActiveManualOverride
    }

    public init() {}

    public static func clampRPM(_ target: Double, min: Double, max: Double) -> Double {
        guard min.isFinite, max.isFinite, max >= min else { return Swift.max(0, target) }
        return Swift.min(max, Swift.max(min, target))
    }

    public func readFanCount() -> Int {
        guard let val = smc.readKey("FNum")?.numericValue, val.isFinite else {
            return 0
        }
        let count = Int(val.rounded())
        return (count >= 0 && count <= 8) ? count : 0
    }

    public func collect() -> FanSnapshot {
        let count = readFanCount()
        guard count > 0 else {
            setOverrideFlag(false)
            return FanSnapshot(fans: [])
        }

        let forceMask = Int(smc.readKey("FS! ")?.numericValue ?? 0)
        var fans: [FanInfo] = []
        fans.reserveCapacity(count)

        var anyManual = false
        for i in 0..<count {
            let actual = smc.readKey("F\(i)Ac")?.numericValue ?? 0
            let minRPM = smc.readKey("F\(i)Mn")?.numericValue ?? 0
            let maxRPM = smc.readKey("F\(i)Mx")?.numericValue ?? 0
            let target = smc.readKey("F\(i)Tg")?.numericValue ?? actual
            let name = smc.readKey("F\(i)ID")?.fanName ?? "Fan \(i + 1)"

            let mode: FanMode
            if let mdVal = smc.readKey("F\(i)Md")?.numericValue {
                mode = Int(mdVal.rounded()) != 0 ? .manual : .auto
            } else {
                mode = ((forceMask & (1 << i)) != 0) ? .manual : .auto
            }

            if mode == .manual {
                anyManual = true
            }

            fans.append(
                FanInfo(
                    id: i,
                    name: name,
                    currentRPM: max(0, actual),
                    minRPM: max(0, minRPM),
                    maxRPM: max(minRPM, maxRPM),
                    targetRPM: max(0, target),
                    mode: mode
                )
            )
        }

        setOverrideFlag(anyManual)
        return FanSnapshot(fans: fans)
    }

    private func setOverrideFlag(_ value: Bool) {
        stateLock.lock()
        _hasActiveManualOverride = value
        stateLock.unlock()
    }

    // MARK: - User-facing control methods (fast direct write -> AppleScript admin fallback)

    public func setFanTarget(index: Int, rpm: Double) -> Result<Void, FanControlError> {
        let snapshot = collect()
        guard index >= 0, index < snapshot.fans.count else {
            return .failure(.invalidFanIndex)
        }
        let fan = snapshot.fans[index]
        let clamped = Self.clampRPM(rpm, min: fan.minRPM, max: fan.maxRPM)

        // Try direct write first (works if already running privileged)
        if case .success = applyDirectSetFanTarget(index: index, rpm: clamped) {
            setOverrideFlag(true)
            return .success(())
        }

        // Fall back to macOS native admin prompt calling our own binary with --smc-fan-control
        let args = ["--smc-fan-control", "set", "\(index)", "\(Int(clamped.rounded()))"]
        let result = runPrivilegedHelper(arguments: args)
        if case .success = result {
            setOverrideFlag(true)
        }
        return result
    }

    public func setFanAuto(index: Int) -> Result<Void, FanControlError> {
        let count = readFanCount()
        guard index >= 0, index < count else {
            return .failure(.invalidFanIndex)
        }

        if case .success = applyDirectSetFanAuto(index: index) {
            _ = collect()
            return .success(())
        }

        let args = ["--smc-fan-control", "auto", "\(index)"]
        let result = runPrivilegedHelper(arguments: args)
        if case .success = result {
            _ = collect()
        }
        return result
    }

    public func resetAllFansToAuto() -> Result<Void, FanControlError> {
        let count = readFanCount()
        guard count > 0 else { return .success(()) }

        if case .success = applyDirectResetAllFansToAuto() {
            setOverrideFlag(false)
            return .success(())
        }

        let result = runPrivilegedHelper(arguments: ["--smc-fan-control", "auto-all"])
        if case .success = result {
            setOverrideFlag(false)
        }
        return result
    }

    // MARK: - Direct SMC Writes (used inside privileged CLI helper mode)

    public func applyDirectSetFanTarget(index: Int, rpm: Double) -> Result<Void, FanControlError> {
        let count = readFanCount()
        guard index >= 0, index < count else { return .failure(.invalidFanIndex) }

        guard let minVal = smc.readKey("F\(index)Mn")?.numericValue,
              let maxVal = smc.readKey("F\(index)Mx")?.numericValue,
              let targetKey = smc.readKey("F\(index)Tg") else {
            return .failure(.fanNotFound)
        }

        let clamped = Self.clampRPM(rpm, min: minVal, max: maxVal)
        guard let encoded = SMCClient.encodeFanTarget(rpm: clamped, dataType: targetKey.dataType) else {
            return .failure(.unsupportedKeyFormat)
        }

        // Enable manual mode via F{i}Md (Apple Silicon / T2) or FS! (Intel)
        if let mdKey = smc.readKey("F\(index)Md") {
            let kr = smc.writeKey("F\(index)Md", bytes: [UInt8](repeating: 1, count: min(1, mdKey.dataSize)))
            if kr != kIOReturnSuccess {
                return .failure(.writeFailed(kr))
            }
        } else if let fsKey = smc.readKey("FS! ") {
            let currentMask = UInt16(fsKey.numericValue ?? 0)
            let newMask = currentMask | UInt16(1 << index)
            let kr = smc.writeKey("FS! ", bytes: [UInt8((newMask >> 8) & 0xFF), UInt8(newMask & 0xFF)])
            if kr != kIOReturnSuccess {
                return .failure(.writeFailed(kr))
            }
        }

        let kr = smc.writeKey("F\(index)Tg", bytes: encoded)
        if kr != kIOReturnSuccess {
            return .failure(.writeFailed(kr))
        }
        return .success(())
    }

    public func applyDirectSetFanAuto(index: Int) -> Result<Void, FanControlError> {
        let count = readFanCount()
        guard index >= 0, index < count else { return .failure(.invalidFanIndex) }

        if smc.readKey("F\(index)Md") != nil {
            let kr = smc.writeKey("F\(index)Md", bytes: [0])
            if kr != kIOReturnSuccess {
                return .failure(.writeFailed(kr))
            }
            return .success(())
        } else if let fsKey = smc.readKey("FS! ") {
            let currentMask = UInt16(fsKey.numericValue ?? 0)
            let newMask = currentMask & ~UInt16(1 << index)
            let kr = smc.writeKey("FS! ", bytes: [UInt8((newMask >> 8) & 0xFF), UInt8(newMask & 0xFF)])
            if kr != kIOReturnSuccess {
                return .failure(.writeFailed(kr))
            }
            return .success(())
        }

        return .failure(.fanNotFound)
    }

    public func applyDirectResetAllFansToAuto() -> Result<Void, FanControlError> {
        let count = readFanCount()
        for i in 0..<count {
            if case .failure(let err) = applyDirectSetFanAuto(index: i) {
                return .failure(err)
            }
        }
        return .success(())
    }

    // MARK: - CLI Privileged Helper Invocation

    private func runPrivilegedHelper(arguments: [String]) -> Result<Void, FanControlError> {
        guard let execPath = Bundle.main.executablePath, !execPath.isEmpty else {
            return .failure(.helperUnavailable)
        }

        func shellQuote(_ str: String) -> String {
            "'" + str.replacingOccurrences(of: "'", with: "'\\''") + "'"
        }

        let command = ([execPath] + arguments).map(shellQuote).joined(separator: " ")
        let escapedForAppleScript = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escapedForAppleScript)\" with administrator privileges"

        var errorDict: NSDictionary?
        guard let script = NSAppleScript(source: source) else {
            return .failure(.scriptError("Failed to prepare authorization script."))
        }

        _ = script.executeAndReturnError(&errorDict)
        if let errorDict {
            let code = (errorDict[NSAppleScript.errorNumber] as? Int) ?? 0
            if code == -128 {
                return .failure(.privilegeDenied)
            }
            let message = (errorDict[NSAppleScript.errorMessage] as? String) ?? "Authorization failed (\(code))."
            return .failure(.scriptError(message))
        }
        return .success(())
    }

    public static func runCLICommand(args: [String]) -> Int32 {
        // Expected: [action, ...] where action is "set <idx> <rpm>", "auto <idx>", "auto-all"
        guard let action = args.first else {
            fputs("Missing fan control action.\n", stderr)
            return 2
        }

        let controller = FanController.shared
        switch action {
        case "set":
            guard args.count >= 3,
                  let idx = Int(args[1]),
                  let rpm = Double(args[2]) else {
                fputs("Usage: --smc-fan-control set <index> <rpm>\n", stderr)
                return 2
            }
            switch controller.applyDirectSetFanTarget(index: idx, rpm: rpm) {
            case .success: return 0
            case .failure(let err):
                fputs("\(err.localizedDescription)\n", stderr)
                return 1
            }

        case "auto":
            guard args.count >= 2, let idx = Int(args[1]) else {
                fputs("Usage: --smc-fan-control auto <index>\n", stderr)
                return 2
            }
            switch controller.applyDirectSetFanAuto(index: idx) {
            case .success: return 0
            case .failure(let err):
                fputs("\(err.localizedDescription)\n", stderr)
                return 1
            }

        case "auto-all":
            switch controller.applyDirectResetAllFansToAuto() {
            case .success: return 0
            case .failure(let err):
                fputs("\(err.localizedDescription)\n", stderr)
                return 1
            }

        default:
            fputs("Unknown action: \(action)\n", stderr)
            return 2
        }
    }
}
