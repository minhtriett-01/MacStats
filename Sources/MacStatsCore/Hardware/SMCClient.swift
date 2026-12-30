import Foundation
import IOKit
import CHardwareBridge

public struct SMCValue: Sendable {
    public let key: String
    public let dataType: UInt32
    public let dataSize: Int
    public let bytes: [UInt8]

    public var numericValue: Double? {
        SMCClient.decodeValue(type: dataType, size: dataSize, bytes: bytes)
    }

    public var fanName: String? {
        SMCClient.decodeFanName(type: dataType, bytes: bytes)
    }
}

public final class SMCClient: @unchecked Sendable {
    public static let typeFlt: UInt32  = 0x666C7420 // "flt " (Apple Silicon little-endian IEEE 754 float)
    public static let typeSp78: UInt32 = 0x73703738 // "sp78" (big-endian signed 8.8 fixed point)
    public static let typeFpe2: UInt32 = 0x66706532 // "fpe2" (big-endian unsigned 14.2 fixed point)
    public static let typeUi8: UInt32  = 0x75693820 // "ui8 "
    public static let typeUi16: UInt32 = 0x75693136 // "ui16"
    public static let typeUi32: UInt32 = 0x75693332 // "ui32"
    public static let typeSi8: UInt32  = 0x73693820 // "si8 "
    public static let typeSi16: UInt32 = 0x73693136 // "si16"
    public static let typeFlag: UInt32 = 0x666C6167 // "flag"
    public static let typeFds: UInt32  = 0x7B666473 // "{fds"
    public static let typeCh8: UInt32  = 0x6368382A // "ch8*"

    private let lock = NSLock()
    private var connection: io_connect_t = IO_OBJECT_NULL
    private var cachedTempKeys: [String]?
    private var cachedPowerKeys: [String]?
    /// A key's type and size never change, so they are asked for only once.
    private var cachedKeyInfo: [UInt32: (type: UInt32, size: UInt32)] = [:]

    public static let shared = SMCClient()

    public init() {}

    deinit {
        close()
    }

    public static func fourCharCode(_ key: String) -> UInt32 {
        var result: UInt32 = 0
        for byte in key.utf8.prefix(4) {
            result = (result << 8) | UInt32(byte)
        }
        return result
    }

    public static func keyString(from code: UInt32) -> String {
        let bytes: [UInt8] = [
            UInt8((code >> 24) & 0xFF),
            UInt8((code >> 16) & 0xFF),
            UInt8((code >> 8) & 0xFF),
            UInt8(code & 0xFF)
        ]
        return String(bytes: bytes, encoding: .ascii) ?? ""
    }

    public static func decodeValue(type: UInt32, size: Int, bytes: [UInt8]) -> Double? {
        guard size > 0, bytes.count >= size else { return nil }
        switch type {
        case typeFlt:
            guard size >= 4 else { return nil }
            let raw = UInt32(bytes[0]) |
                      (UInt32(bytes[1]) << 8) |
                      (UInt32(bytes[2]) << 16) |
                      (UInt32(bytes[3]) << 24)
            let value = Double(Float(bitPattern: raw))
            return value.isFinite ? value : nil

        case typeSp78:
            guard size >= 2 else { return nil }
            let raw = Int16(bitPattern: (UInt16(bytes[0]) << 8) | UInt16(bytes[1]))
            return Double(raw) / 256.0

        case typeFpe2:
            guard size >= 2 else { return nil }
            let raw = (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
            return Double(raw) / 4.0

        case typeUi8, typeFlag:
            return Double(bytes[0])

        case typeUi16:
            guard size >= 2 else { return nil }
            let raw = (UInt16(bytes[0]) << 8) | UInt16(bytes[1])
            return Double(raw)

        case typeUi32:
            guard size >= 4 else { return nil }
            let raw = (UInt32(bytes[0]) << 24) |
                      (UInt32(bytes[1]) << 16) |
                      (UInt32(bytes[2]) << 8) |
                      UInt32(bytes[3])
            return Double(raw)

        case typeSi8:
            return Double(Int8(bitPattern: bytes[0]))

        case typeSi16:
            guard size >= 2 else { return nil }
            let raw = Int16(bitPattern: (UInt16(bytes[0]) << 8) | UInt16(bytes[1]))
            return Double(raw)

        default:
            return nil
        }
    }

    public static func encodeFanTarget(rpm: Double, dataType: UInt32) -> [UInt8]? {
        guard rpm.isFinite, rpm >= 0 else { return nil }
        switch dataType {
        case typeFlt:
            let bitPattern = Float(rpm).bitPattern
            return [
                UInt8(bitPattern & 0xFF),
                UInt8((bitPattern >> 8) & 0xFF),
                UInt8((bitPattern >> 16) & 0xFF),
                UInt8((bitPattern >> 24) & 0xFF)
            ]
        case typeFpe2:
            let clamped = min(Double(UInt16.max / 4), max(0, rpm))
            let raw = UInt16((clamped * 4.0).rounded())
            return [
                UInt8((raw >> 8) & 0xFF),
                UInt8(raw & 0xFF)
            ]
        default:
            return nil
        }
    }

    public static func decodeFanName(type: UInt32, bytes: [UInt8]) -> String? {
        if type == typeFds && bytes.count >= 16 {
            let slice = bytes[4..<16]
            let trimmed = slice.prefix { $0 != 0 }
            let name = String(bytes: trimmed, encoding: .ascii)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (name?.isEmpty == false) ? name : nil
        }
        if type == typeCh8 {
            let trimmed = bytes.prefix { $0 != 0 }
            let name = String(bytes: trimmed, encoding: .ascii)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (name?.isEmpty == false) ? name : nil
        }
        return nil
    }

    public func open() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return openLocked()
    }

    private func openLocked() -> Bool {
        if connection != IO_OBJECT_NULL {
            return true
        }
        var conn: io_connect_t = IO_OBJECT_NULL
        let kr = mp_smc_open(&conn)
        if kr == kIOReturnSuccess && conn != IO_OBJECT_NULL {
            connection = conn
            return true
        }
        return false
    }

    public func close() {
        lock.lock()
        defer { lock.unlock() }
        if connection != IO_OBJECT_NULL {
            mp_smc_close(connection)
            connection = IO_OBJECT_NULL
        }
        cachedKeyInfo.removeAll()
    }

    public func readKey(_ key: String) -> SMCValue? {
        guard key.utf8.count == 4 else { return nil }
        lock.lock()
        defer { lock.unlock() }
        return readKeyLocked(key)
    }

    private func readKeyLocked(_ key: String) -> SMCValue? {
        guard openLocked() else { return nil }
        var type: UInt32 = 0
        var size: UInt32 = 0
        var buf = [UInt8](repeating: 0, count: 32)
        let code = Self.fourCharCode(key)
        if let info = cachedKeyInfo[code] {
            if mp_smc_read_bytes(connection, code, info.size, &buf) == kIOReturnSuccess {
                return SMCValue(key: key, dataType: info.type, dataSize: Int(info.size), bytes: buf)
            }
            cachedKeyInfo[code] = nil
        }
        let kr = mp_smc_read_key(connection, code, &type, &size, &buf)
        guard kr == kIOReturnSuccess, size > 0 else { return nil }
        cachedKeyInfo[code] = (type, size)
        return SMCValue(key: key, dataType: type, dataSize: Int(size), bytes: buf)
    }

    public func writeKey(_ key: String, bytes: [UInt8]) -> IOReturn {
        guard key.utf8.count == 4, !bytes.isEmpty, bytes.count <= 32 else {
            return kIOReturnBadArgument
        }
        lock.lock()
        defer { lock.unlock() }
        guard openLocked() else { return kIOReturnNotFound }
        var padded = [UInt8](repeating: 0, count: 32)
        for i in 0..<bytes.count {
            padded[i] = bytes[i]
        }
        let code = Self.fourCharCode(key)
        return mp_smc_write_key(connection, code, UInt32(bytes.count), padded)
    }

    public func readAllTemperatures(where isWanted: (String) -> Bool = { _ in true }) -> [(key: String, celsius: Double)] {
        lock.lock()
        defer { lock.unlock() }
        guard openLocked() else { return [] }

        if cachedTempKeys == nil {
            cachedTempKeys = discoverTemperatureKeysLocked()
        }
        guard let keys = cachedTempKeys else { return [] }

        var results: [(key: String, celsius: Double)] = []
        results.reserveCapacity(keys.count)
        for key in keys where isWanted(key) {
            guard let val = readKeyLocked(key),
                  let temp = val.numericValue,
                  SensorCatalog.isValidTemperature(temp) else {
                continue
            }
            results.append((key: key, celsius: temp))
        }
        return results
    }

    private func discoverTemperatureKeysLocked() -> [String] {
        var count: UInt32 = 0
        guard mp_smc_key_count(connection, &count) == kIOReturnSuccess, count > 0, count < 10_000 else {
            return []
        }

        var keys: [String] = []
        for idx in 0..<count {
            var code: UInt32 = 0
            guard mp_smc_key_at_index(connection, idx, &code) == kIOReturnSuccess else { continue }
            let key = Self.keyString(from: code)
            guard key.count == 4, key.hasPrefix("T") else { continue }
            // Check data type once during initial scan
            if let val = readKeyLocked(key),
               val.dataType == Self.typeFlt || val.dataType == Self.typeSp78 {
                keys.append(key)
            }
        }
        return keys
    }

    public func readAllPowerSensors() -> [(key: String, watts: Double)] {
        lock.lock()
        defer { lock.unlock() }
        guard openLocked() else { return [] }

        if cachedPowerKeys == nil {
            cachedPowerKeys = discoverPowerKeysLocked()
        }
        guard let keys = cachedPowerKeys else { return [] }

        var results: [(key: String, watts: Double)] = []
        results.reserveCapacity(keys.count)
        for key in keys {
            guard let val = readKeyLocked(key),
                  let watts = val.numericValue,
                  PowerCollector.isValidWatts(watts) else {
                continue
            }
            results.append((key: key, watts: watts))
        }
        return results
    }

    private func discoverPowerKeysLocked() -> [String] {
        var count: UInt32 = 0
        guard mp_smc_key_count(connection, &count) == kIOReturnSuccess, count > 0, count < 10_000 else {
            return []
        }

        var keys: [String] = []
        for idx in 0..<count {
            var code: UInt32 = 0
            guard mp_smc_key_at_index(connection, idx, &code) == kIOReturnSuccess else { continue }
            let key = Self.keyString(from: code)
            guard key.count == 4, key.hasPrefix("P") else { continue }
            if let val = readKeyLocked(key),
               val.dataType == Self.typeFlt || val.dataType == Self.typeSp78 || val.dataType == Self.typeFpe2 {
                keys.append(key)
            }
        }
        return keys
    }
}
