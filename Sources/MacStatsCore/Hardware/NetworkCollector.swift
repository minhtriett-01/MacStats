import Foundation
import Darwin
import CoreWLAN

public final class NetworkCollector: @unchecked Sendable {
    private var previousRxBytes: UInt64?
    private var previousTxBytes: UInt64?
    private var previousTimestamp: Date?
    private var sessionRxBytes: UInt64 = 0
    private var sessionTxBytes: UInt64 = 0
    private var cachedPublicIP: String?

    public init() {}

    public func setPublicIP(_ ip: String?) {
        cachedPublicIP = ip
    }

    public func collect() -> NetworkSnapshot {
        var totalRx: UInt64 = 0
        var totalTx: UInt64 = 0
        var activeInterface = "en0"
        var localIPv4: String?
        var interfaceTraffic: [String: UInt64] = [:]

        var ifaddrsPtr: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&ifaddrsPtr) == 0, let first = ifaddrsPtr {
            defer { freeifaddrs(first) }
            var ptr: UnsafeMutablePointer<ifaddrs>? = first
            while let current = ptr {
                defer { ptr = current.pointee.ifa_next }
                guard let namePtr = current.pointee.ifa_name else { continue }
                let name = String(cString: namePtr)
                let flags = Int32(current.pointee.ifa_flags)
                let isUp = (flags & IFF_UP) != 0
                let isLoopback = (flags & IFF_LOOPBACK) != 0
                guard isUp, !isLoopback else { continue }

                // Count only physical en* interfaces to avoid double counting tunnels/bridges/AWDL
                guard name.hasPrefix("en") else { continue }

                if let addr = current.pointee.ifa_addr {
                    let family = Int32(addr.pointee.sa_family)
                    if family == AF_LINK, let rawData = current.pointee.ifa_data {
                        let data = rawData.assumingMemoryBound(to: if_data.self).pointee
                        let rx = UInt64(data.ifi_ibytes)
                        let tx = UInt64(data.ifi_obytes)
                        totalRx &+= rx
                        totalTx &+= tx
                        interfaceTraffic[name] = (interfaceTraffic[name] ?? 0) &+ rx &+ tx
                    } else if family == AF_INET {
                        var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                        if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0 {
                            let ip = String(cString: hostname)
                            if !ip.hasPrefix("169.254.") {
                                if localIPv4 == nil || name == "en0" {
                                    localIPv4 = ip
                                    activeInterface = name
                                }
                            }
                        }
                    }
                }
            }
        }

        if localIPv4 == nil, let busiest = interfaceTraffic.max(by: { $0.value < $1.value })?.key {
            activeInterface = busiest
        }

        let now = Date()
        var rxRate: Double = 0
        var txRate: Double = 0
        if let prevRx = previousRxBytes,
           let prevTx = previousTxBytes,
           let prevTime = previousTimestamp {
            let dt = now.timeIntervalSince(prevTime)
            if dt > 0.1 {
                let dRx = totalRx >= prevRx ? (totalRx - prevRx) : 0
                let dTx = totalTx >= prevTx ? (totalTx - prevTx) : 0
                // Guard against counter wrap/interface reset spikes
                if dRx < 50_000_000_000 {
                    rxRate = Double(dRx) / dt
                    sessionRxBytes &+= dRx
                }
                if dTx < 50_000_000_000 {
                    txRate = Double(dTx) / dt
                    sessionTxBytes &+= dTx
                }
            }
        }
        previousRxBytes = totalRx
        previousTxBytes = totalTx
        previousTimestamp = now

        // CoreWLAN info (SSID may be nil without macOS Location permission — handled gracefully)
        var isWiFi = false
        var ssid: String?
        var rssi: Int?
        if let wifi = CWWiFiClient.shared().interface() {
            if wifi.powerOn() && wifi.interfaceName == activeInterface {
                isWiFi = true
            } else if wifi.powerOn() && wifi.rssiValue() != 0 {
                isWiFi = true
            }
            if isWiFi {
                let rawSSID = wifi.ssid()
                if let rawSSID, !rawSSID.isEmpty {
                    ssid = rawSSID
                }
                let rawRSSI = wifi.rssiValue()
                if rawRSSI != 0 {
                    rssi = rawRSSI
                }
            }
        }

        return NetworkSnapshot(
            downloadBytesPerSec: rxRate,
            uploadBytesPerSec: txRate,
            sessionDownloadBytes: sessionRxBytes,
            sessionUploadBytes: sessionTxBytes,
            primaryInterface: activeInterface,
            isWiFi: isWiFi,
            wifiSSID: ssid,
            wifiRSSI: rssi,
            localIPv4: localIPv4,
            publicIP: cachedPublicIP
        )
    }

    public static func fetchPublicIP() async -> String? {
        guard let url = URL(string: "https://api.ipify.org") else { return nil }
        var request = URLRequest(url: url, timeoutInterval: 5.0)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            let ip = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (ip?.isEmpty == false) ? ip : nil
        } catch {
            return nil
        }
    }
}
