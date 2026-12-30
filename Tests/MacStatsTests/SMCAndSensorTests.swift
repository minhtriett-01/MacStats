import XCTest
@testable import MacStatsCore

final class SMCAndSensorTests: XCTestCase {
    func testDecodeFloatLittleEndian() {
        let target: Float = 54.75
        let bits = target.bitPattern
        let bytes: [UInt8] = [
            UInt8(bits & 0xFF),
            UInt8((bits >> 8) & 0xFF),
            UInt8((bits >> 16) & 0xFF),
            UInt8((bits >> 24) & 0xFF)
        ]
        let decoded = SMCClient.decodeValue(type: SMCClient.typeFlt, size: 4, bytes: bytes)
        XCTAssertNotNil(decoded)
        XCTAssertEqual(decoded!, 54.75, accuracy: 0.001)
    }

    func testDecodeSp78PositiveAndNegative() {
        // +42.5 => 42.5 * 256 = 10880 = 0x2A80
        let pos = SMCClient.decodeValue(type: SMCClient.typeSp78, size: 2, bytes: [0x2A, 0x80])
        XCTAssertEqual(pos!, 42.5, accuracy: 0.001)

        // -12.25 => -12.25 * 256 = -3136 = 0xF3C0
        let neg = SMCClient.decodeValue(type: SMCClient.typeSp78, size: 2, bytes: [0xF3, 0xC0])
        XCTAssertEqual(neg!, -12.25, accuracy: 0.001)
    }

    func testDecodeFpe2() {
        // 2400 RPM => 2400 * 4 = 9600 = 0x2580
        let rpm = SMCClient.decodeValue(type: SMCClient.typeFpe2, size: 2, bytes: [0x25, 0x80])
        XCTAssertEqual(rpm!, 2400.0, accuracy: 0.001)
    }

    func testDecodeIntegersAndFlag() {
        XCTAssertEqual(SMCClient.decodeValue(type: SMCClient.typeUi8, size: 1, bytes: [0x02]), 2.0)
        XCTAssertEqual(SMCClient.decodeValue(type: SMCClient.typeFlag, size: 1, bytes: [0x01]), 1.0)
        XCTAssertEqual(SMCClient.decodeValue(type: SMCClient.typeUi16, size: 2, bytes: [0x01, 0x00]), 256.0)
        XCTAssertEqual(SMCClient.decodeValue(type: SMCClient.typeUi32, size: 4, bytes: [0x00, 0x00, 0x02, 0x00]), 512.0)
        XCTAssertEqual(SMCClient.decodeValue(type: SMCClient.typeSi8, size: 1, bytes: [0xFE]), -2.0)
        XCTAssertEqual(SMCClient.decodeValue(type: SMCClient.typeSi16, size: 2, bytes: [0xFF, 0xF6]), -10.0)
    }

    func testEncodeFanTargetRoundTrip() {
        // Apple Silicon flt
        let fltBytes = SMCClient.encodeFanTarget(rpm: 3150.0, dataType: SMCClient.typeFlt)
        XCTAssertNotNil(fltBytes)
        let fltDecoded = SMCClient.decodeValue(type: SMCClient.typeFlt, size: 4, bytes: fltBytes!)
        XCTAssertEqual(fltDecoded!, 3150.0, accuracy: 0.5)

        // Intel fpe2
        let fpe2Bytes = SMCClient.encodeFanTarget(rpm: 4200.0, dataType: SMCClient.typeFpe2)
        XCTAssertNotNil(fpe2Bytes)
        let fpe2Decoded = SMCClient.decodeValue(type: SMCClient.typeFpe2, size: 2, bytes: fpe2Bytes!)
        XCTAssertEqual(fpe2Decoded!, 4200.0, accuracy: 0.5)
    }

    func testDecodeFanName() {
        // {fds: 4 header bytes + "Left side\0..."
        var fdsBytes = [UInt8](repeating: 0, count: 16)
        let nameBytes = Array("Left side".utf8)
        for (idx, b) in nameBytes.enumerated() {
            fdsBytes[4 + idx] = b
        }
        XCTAssertEqual(SMCClient.decodeFanName(type: SMCClient.typeFds, bytes: fdsBytes), "Left side")

        let ch8Bytes = Array("Exhaust".utf8) + [0, 0]
        XCTAssertEqual(SMCClient.decodeFanName(type: SMCClient.typeCh8, bytes: ch8Bytes), "Exhaust")
    }

    func testSensorCatalogCategorizationAndFiltering() {
        let readings = SensorCatalog.buildReadings(
            hid: [
                ("pACC MTR Temp Sensor9", 68.5),
                ("pACC MTR Temp Sensor8", 62.0),
                ("eACC MTR Temp Sensor5", 49.0),
                ("SOC MTR Temp Sensor0", 53.0),
                ("NAND CH0 temp", 38.0),
                ("gas gauge battery", 34.0),
                ("Bogus Zero", 0.0),
                ("Bogus High", 129.0),
                ("Bogus NaN", .nan),
                ("Bogus Neg", -4.0)
            ],
            smc: [
                ("TC0P", 70.0),
                ("TG0P", 58.0)
            ],
            batteryTempC: 35.0
        )

        // All bogus readings filtered out; AppleSmartBattery deduplicated because gas gauge exists
        XCTAssertEqual(readings.count, 8)
        XCTAssertFalse(readings.contains { $0.rawName.contains("Bogus") })
        XCTAssertFalse(readings.contains { $0.source == .battery })

        let peakSummary = SensorCatalog.summarize(readings: readings, headlineMode: .peak)
        XCTAssertEqual(peakSummary.peak!, 70.0, accuracy: 0.01)
        XCTAssertEqual(peakSummary.headline!, 70.0, accuracy: 0.01)
        XCTAssertEqual(peakSummary.gpu!, 58.0, accuracy: 0.01)
        XCTAssertEqual(peakSummary.ssd!, 38.0, accuracy: 0.01)

        let avgSummary = SensorCatalog.summarize(readings: readings, headlineMode: .average)
        // CPU temps: 68.5, 62.0, 49.0, 70.0 => avg = 62.375
        XCTAssertEqual(avgSummary.avgCPU!, 62.375, accuracy: 0.01)
        XCTAssertEqual(avgSummary.headline!, 62.375, accuracy: 0.01)
    }

    func testFanClampRPM() {
        XCTAssertEqual(FanController.clampRPM(500, min: 1200, max: 5800), 1200)
        XCTAssertEqual(FanController.clampRPM(9000, min: 1200, max: 5800), 5800)
        XCTAssertEqual(FanController.clampRPM(3000, min: 1200, max: 5800), 3000)
    }

    func testPowerCollectorPrefersPSTRAndCategorizes() {
        let battery = BatterySnapshot(
            hasBattery: true,
            isCharging: true,
            isPluggedIn: true,
            powerWatts: 18.2,
            adapterWatts: 67
        )
        let snap = PowerCollector.buildSnapshot(
            smcPower: [
                ("PSTR", 24.5),
                ("PDTR", 30.2),
                ("PC0C", 8.1),
                ("PCPC", 9.0),
                ("PG0R", 4.4),
                ("PCPG", 3.2),
                ("PM0R", 1.8),
                ("PB0R", 12.0),
                ("PHPC", 1.2),
                ("PX99", 0.5),
                // Invalid readings to filter out
                ("PBAD", 0.0),
                ("PLOW", 0.01),
                ("PNEG", -2.5),
                ("PMAX", 400.0),
                ("PHIG", 650.0),
                ("PNAN", .nan),
                ("PINF", .infinity)
            ],
            battery: battery
        )

        XCTAssertEqual(snap.systemTotalWatts, 24.5)
        XCTAssertEqual(snap.dcInWatts, 30.2)
        XCTAssertEqual(snap.batteryWatts, 18.2)
        XCTAssertFalse(snap.isFromBatteryFallback)
        XCTAssertEqual(snap.headlineWatts, 24.5)
        XCTAssertTrue(snap.isCharging)
        XCTAssertTrue(snap.isPluggedIn)
        XCTAssertEqual(snap.adapterWatts, 67)
        XCTAssertEqual(snap.sensors.count, 10)

        let byKey = Dictionary(uniqueKeysWithValues: snap.sensors.map { ($0.key, $0) })
        XCTAssertEqual(byKey["PSTR"]?.category, .system)
        XCTAssertEqual(byKey["PSTR"]?.displayName, "System Total")
        XCTAssertEqual(byKey["PDTR"]?.category, .dcIn)
        XCTAssertEqual(byKey["PDTR"]?.displayName, "DC In / Adapter")
        XCTAssertEqual(byKey["PC0C"]?.category, .cpu)
        XCTAssertEqual(byKey["PCPC"]?.category, .cpu)
        XCTAssertEqual(byKey["PG0R"]?.category, .gpu)
        XCTAssertEqual(byKey["PCPG"]?.category, .gpu)
        XCTAssertEqual(byKey["PM0R"]?.category, .memory)
        XCTAssertEqual(byKey["PB0R"]?.category, .battery)
        XCTAssertEqual(byKey["PHPC"]?.category, .system)
        XCTAssertEqual(byKey["PX99"]?.category, .other)

        let grouped = snap.groupedSensors
        XCTAssertEqual(grouped.map(\.category), [.system, .dcIn, .cpu, .gpu, .memory, .battery, .other])
        XCTAssertEqual(grouped.first(where: { $0.category == .cpu })?.readings.map(\.key), ["PCPC", "PC0C"])
    }

    func testPowerCollectorBatteryFallbackAndDCInFallback() {
        let discharging = BatterySnapshot(hasBattery: true, isCharging: false, isPluggedIn: false, powerWatts: -11.4)
        let fallbackSnap = PowerCollector.buildSnapshot(smcPower: [], battery: discharging)
        XCTAssertNil(fallbackSnap.systemTotalWatts)
        XCTAssertTrue(fallbackSnap.isFromBatteryFallback)
        XCTAssertEqual(fallbackSnap.headlineWatts, 11.4)

        let idleBattery = BatterySnapshot(hasBattery: true, isCharging: false, isPluggedIn: true, powerWatts: 0.02)
        let dcOnlySnap = PowerCollector.buildSnapshot(smcPower: [("PDTR", 15.6)], battery: idleBattery)
        XCTAssertNil(dcOnlySnap.systemTotalWatts)
        XCTAssertFalse(dcOnlySnap.isFromBatteryFallback)
        XCTAssertEqual(dcOnlySnap.headlineWatts, 15.6)

        let emptySnap = PowerCollector.buildSnapshot(smcPower: [], battery: idleBattery)
        XCTAssertNil(emptySnap.headlineWatts)
        XCTAssertFalse(emptySnap.isFromBatteryFallback)
    }

    func testPowerCollectorDeduplicatesAndValidatesBounds() {
        XCTAssertFalse(PowerCollector.isValidWatts(.nan))
        XCTAssertFalse(PowerCollector.isValidWatts(.infinity))
        XCTAssertFalse(PowerCollector.isValidWatts(-1.0))
        XCTAssertFalse(PowerCollector.isValidWatts(0.01))
        XCTAssertTrue(PowerCollector.isValidWatts(0.02))
        XCTAssertTrue(PowerCollector.isValidWatts(399.99))
        XCTAssertFalse(PowerCollector.isValidWatts(400.0))

        let snap = PowerCollector.buildSnapshot(
            smcPower: [("pstr", 12.0), ("PSTR", 18.0)],
            battery: BatterySnapshot()
        )
        XCTAssertEqual(snap.sensors.count, 1)
        XCTAssertEqual(snap.systemTotalWatts, 12.0)
    }

    func testPowerCollectorExcludesStaticBudgetKeys() {
        let snap = PowerCollector.buildSnapshot(
            smcPower: [
                ("PSTR", 8.06),
                ("PHPC", 3.69),
                ("PHPS", 3.42),
                ("PMVC", 2.97),
                ("PHPB", 65.0),
                ("PHPM", 45.0),
                ("PZL0", 65.0),
                ("pzl1", 30.0)
            ],
            battery: BatterySnapshot(hasBattery: true, powerWatts: -8.39)
        )

        let keys = Set(snap.sensors.map(\.key))
        XCTAssertEqual(keys, ["PSTR", "PHPC", "PHPS", "PMVC"])
        XCTAssertFalse(keys.contains("PHPB"))
        XCTAssertFalse(keys.contains("PHPM"))
        XCTAssertFalse(keys.contains("PZL0"))
        XCTAssertFalse(keys.contains("PZL1"))
        XCTAssertEqual(snap.systemTotalWatts, 8.06)
        XCTAssertEqual(snap.headlineWatts, 8.06)
        XCTAssertFalse(snap.isFromBatteryFallback)
    }
}
