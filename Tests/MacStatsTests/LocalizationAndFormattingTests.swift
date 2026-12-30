import XCTest
@testable import MacStatsCore

final class LocalizationAndFormattingTests: XCTestCase {
    func testAllKeysLocalizedInEnglishAndVietnamese() {
        for key in L10nKey.allCases {
            let en = L10n.string(key, language: .en)
            let vi = L10n.string(key, language: .vi)
            XCTAssertFalse(en.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "Missing EN translation for \(key)")
            XCTAssertFalse(vi.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "Missing VI translation for \(key)")
            XCTAssertNotEqual(en, key.rawValue, "EN fell back to raw key for \(key)")
            XCTAssertNotEqual(vi, key.rawValue, "VI fell back to raw key for \(key)")
        }
    }

    func testTemperatureFormatting() {
        XCTAssertEqual(MPFormat.temp(50.0, unit: .celsius), "50°C")
        XCTAssertEqual(MPFormat.temp(0.0, unit: .fahrenheit), "32°F")
        XCTAssertEqual(MPFormat.temp(100.0, unit: .fahrenheit), "212°F")
        XCTAssertEqual(MPFormat.temp(45.6, unit: .celsius, decimals: 1), "45.6°C")
        XCTAssertEqual(MPFormat.temp(nil, unit: .celsius), "--°C")
    }

    func testByteAndRateFormatting() {
        XCTAssertEqual(MPFormat.bytes(512), "512 B")
        XCTAssertEqual(MPFormat.bytes(1024), "1.0 KB")
        XCTAssertEqual(MPFormat.bytes(1024 * 1024 * 2), "2.0 MB")
        XCTAssertEqual(MPFormat.bytes(1024 * 1024 * 1024 * 8, decimals: 0), "8 GB")

        XCTAssertEqual(MPFormat.rate(0), "0 B/s")
        XCTAssertEqual(MPFormat.rate(2048), "2.0 KB/s")
        XCTAssertEqual(MPFormat.rate(2048, compact: true), "2.0K")
        XCTAssertEqual(MPFormat.rate(1024 * 1024 * 12.5, compact: true), "12.5M")
    }

    func testOtherFormatters() {
        XCTAssertEqual(MPFormat.rpm(2400), "2400 RPM")
        XCTAssertEqual(MPFormat.rpm(2400, compact: true), "2.4k")
        XCTAssertEqual(MPFormat.watts(-14.23, showSign: true), "-14.2 W")
        XCTAssertEqual(MPFormat.watts(28.5, showSign: true), "+28.5 W")
        XCTAssertEqual(MPFormat.duration(minutes: 135, language: .en), "2h 15m")
        XCTAssertEqual(MPFormat.duration(minutes: 135, language: .vi), "2g 15p")
    }

    func testWattsCompactFormatting() {
        XCTAssertEqual(MPFormat.wattsCompact(nil), "--W")
        XCTAssertEqual(MPFormat.wattsCompact(.nan), "--W")
        XCTAssertEqual(MPFormat.wattsCompact(.infinity), "--W")
        XCTAssertEqual(MPFormat.wattsCompact(0.0), "0.0W")
        XCTAssertEqual(MPFormat.wattsCompact(4.5), "4.5W")
        XCTAssertEqual(MPFormat.wattsCompact(-4.5), "4.5W")
        XCTAssertEqual(MPFormat.wattsCompact(9.9), "9.9W")
        XCTAssertEqual(MPFormat.wattsCompact(9.96), "10W")
        XCTAssertEqual(MPFormat.wattsCompact(10.0), "10W")
        XCTAssertEqual(MPFormat.wattsCompact(28.4), "28W")
    }

    func testPowerAndStackedLabelKeysParity() {
        let required: [L10nKey] = [
            .modulePower, .styleStackedLabel,
            .powerTitle, .powerSystemTotal, .powerDCIn, .powerBatteryDraw,
            .powerSensors, .powerHistory, .powerFallbackBattery, .powerNoSensors,
            .powerCatSystem, .powerCatDCIn, .powerCatCPU, .powerCatGPU,
            .powerCatMemory, .powerCatBattery, .powerCatOther
        ]
        let acronyms: Set<L10nKey> = [.powerCatCPU, .powerCatGPU]
        for key in required {
            let en = L10n.string(key, language: .en)
            let vi = L10n.string(key, language: .vi)
            XCTAssertFalse(en.isEmpty)
            XCTAssertFalse(vi.isEmpty)
            XCTAssertNotEqual(en, key.rawValue)
            XCTAssertNotEqual(vi, key.rawValue)
            if !acronyms.contains(key) {
                XCTAssertNotEqual(en, vi, "Expected distinct VI translation for \(key)")
            }
        }
        XCTAssertEqual(MetricModule.power.sfSymbol, "bolt.fill")
        XCTAssertEqual(MetricModule.power.labelKey, .modulePower)
        XCTAssertEqual(MenuBarStyle.allCases.first, .stackedLabel)
    }
}
