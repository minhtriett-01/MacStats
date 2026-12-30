import XCTest
@testable import MacStatsCore

final class RingBufferAndSettingsTests: XCTestCase {
    func testRingBufferCapacityAndOrder() {
        var buf = RingBuffer<Int>(capacity: 4)
        XCTAssertTrue(buf.isEmpty)
        buf.append(1)
        buf.append(2)
        buf.append(3)
        buf.append(4)
        XCTAssertEqual(buf.values, [1, 2, 3, 4])
        buf.append(5)
        buf.append(6)
        XCTAssertEqual(buf.values, [3, 4, 5, 6])
        XCTAssertEqual(buf.latest, 6)
        XCTAssertEqual(buf.count, 4)
    }

    func testDefaultMenuBarModulesForHardwareConfigs() {
        // Fanless MacBook Air (like M1 Air)
        let mba = AppSettings.defaultMenuBarModules(hasBattery: true, fanCount: 0)
        XCTAssertTrue(mba.contains(.thermal))
        XCTAssertTrue(mba.contains(.cpu))
        XCTAssertTrue(mba.contains(.memory))
        XCTAssertTrue(mba.contains(.power))
        XCTAssertTrue(mba.contains(.network))
        XCTAssertTrue(mba.contains(.battery))
        XCTAssertFalse(mba.contains(.fan))

        // MacBook Pro with active fans
        let mbp = AppSettings.defaultMenuBarModules(hasBattery: true, fanCount: 2)
        XCTAssertTrue(mbp.contains(.power))
        XCTAssertTrue(mbp.contains(.battery))
        XCTAssertTrue(mbp.contains(.fan))

        // Desktop Mac Studio / Mac mini
        let desktop = AppSettings.defaultMenuBarModules(hasBattery: false, fanCount: 1)
        XCTAssertTrue(desktop.contains(.power))
        XCTAssertFalse(desktop.contains(.battery))
        XCTAssertTrue(desktop.contains(.fan))
    }

    @MainActor
    func testDefaultStackedLabelStylesAndV2KeyBump() {
        let suiteName = "com.macstats.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Seed legacy v1 keys to confirm v2 defaults take effect cleanly
        defaults.set(["thermal"], forKey: "ms.menuBarModules")
        defaults.set(["cpu": "valueOnly"], forKey: "ms.menuBarStyles")

        let settings = AppSettings(defaults: defaults, hasBattery: true, fanCount: 0)
        XCTAssertTrue(settings.menuBarModules.contains(.power))
        XCTAssertTrue(settings.menuBarModules.contains(.battery))
        for mod in MetricModule.allCases {
            XCTAssertEqual(settings.style(for: mod), .stackedLabel, "Expected .stackedLabel for \(mod)")
        }

        // Clearing the dictionary still falls back to .stackedLabel
        settings.menuBarStyles = [:]
        XCTAssertEqual(settings.style(for: .network), .stackedLabel)
        XCTAssertEqual(settings.style(for: .power), .stackedLabel)
    }

    @MainActor
    func testIndependentBatteryAndPowerToggles() {
        let suiteName = "com.macstats.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(defaults: defaults, hasBattery: true, fanCount: 0)
        XCTAssertTrue(settings.isShownInMenuBar(.battery))
        XCTAssertTrue(settings.isShownInMenuBar(.power))

        // Hiding battery leaves power visible and enabled
        settings.setShownInMenuBar(.battery, shown: false)
        XCTAssertFalse(settings.isShownInMenuBar(.battery))
        XCTAssertTrue(settings.isMonitoringEnabled(.battery))
        XCTAssertTrue(settings.isShownInMenuBar(.power))

        // Disabling power monitoring leaves battery monitoring untouched
        settings.setMonitoringEnabled(.power, enabled: false)
        XCTAssertFalse(settings.isMonitoringEnabled(.power))
        XCTAssertFalse(settings.isShownInMenuBar(.power))
        XCTAssertTrue(settings.isMonitoringEnabled(.battery))
        settings.setShownInMenuBar(.battery, shown: true)
        XCTAssertTrue(settings.isShownInMenuBar(.battery))
        XCTAssertFalse(settings.isShownInMenuBar(.power))
    }

    @MainActor
    func testSettingsToggleConsistency() {
        let suiteName = "com.macstats.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(defaults: defaults, hasBattery: true, fanCount: 0)
        XCTAssertTrue(settings.isShownInMenuBar(.thermal))

        // Disabling background monitoring also hides from menu bar
        settings.setMonitoringEnabled(.thermal, enabled: false)
        XCTAssertFalse(settings.isMonitoringEnabled(.thermal))
        XCTAssertFalse(settings.isShownInMenuBar(.thermal))

        // Showing in menu bar automatically enables monitoring again
        settings.setShownInMenuBar(.gpu, shown: true)
        XCTAssertTrue(settings.isMonitoringEnabled(.gpu))
        XCTAssertTrue(settings.isShownInMenuBar(.gpu))
    }
}
