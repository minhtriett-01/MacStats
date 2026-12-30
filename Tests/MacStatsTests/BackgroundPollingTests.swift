import XCTest
import Combine
@testable import MacStatsCore

final class BackgroundPollingTests: XCTestCase {
    /// Sensors of an imaginary Mac. Remembers which ones the last read asked for.
    private final class FakeSensors {
        var hid: [(name: String, celsius: Double)]
        var smc: [(key: String, celsius: Double)]
        private(set) var lastRead: Set<String> = []

        init(hid: [(name: String, celsius: Double)], smc: [(key: String, celsius: Double)]) {
            self.hid = hid
            self.smc = smc
        }

        var names: Set<String> { Set(hid.map(\.name) + smc.map(\.key)) }

        func shift(by delta: Double) {
            hid = hid.map { ($0.name, $0.celsius + delta) }
            smc = smc.map { ($0.key, $0.celsius + delta) }
        }

        func makeCollector() -> ThermalCollector {
            ThermalCollector { isWanted in
                let hid = self.hid.filter { isWanted($0.name, .iohid) }
                let smc = self.smc.filter { isWanted($0.key, .smc) }
                self.lastRead = Set(hid.map(\.name) + smc.map(\.key))
                return (hid, smc)
            }
        }
    }

    private let computeNames: Set<String> = [
        "pACC MTR Temp Sensor9", "eACC MTR Temp Sensor5", "SOC MTR Temp Sensor0", "GPU MTR Temp Sensor1",
        "Tp01", "Te05", "Tg0D"
    ]

    /// The sensors that do not count for the headline are the hottest ones, so reading them by mistake shows.
    private func mixedSensors() -> FakeSensors {
        FakeSensors(
            hid: [
                ("pACC MTR Temp Sensor9", 68.5), ("eACC MTR Temp Sensor5", 49.1), ("SOC MTR Temp Sensor0", 53.3),
                ("GPU MTR Temp Sensor1", 58.7), ("PMU tdev1", 96.0), ("NAND CH0 temp", 91.0), ("gas gauge battery", 34.0)
            ],
            smc: [("Tp01", 71.2), ("Te05", 47.9), ("Tg0D", 60.4), ("TaLP", 97.0), ("TB0T", 33.0), ("TVD0", 101.0)]
        )
    }

    func testComputeOnlyReadGivesTheHeadlineOfAFullRead() {
        for mode in HeadlineTempMode.allCases {
            let sensors = mixedSensors()
            let collector = sensors.makeCollector()
            _ = collector.collect(headlineMode: mode, batteryTempC: 35)

            sensors.shift(by: 3.3)
            let reduced = collector.collect(headlineMode: mode, batteryTempC: 35, computeOnly: true)
            XCTAssertEqual(sensors.lastRead, computeNames)

            let full = sensors.makeCollector().collect(headlineMode: mode, batteryTempC: 35)
            XCTAssertEqual(sensors.lastRead, sensors.names)

            XCTAssertNotNil(reduced.headlineTempC)
            XCTAssertEqual(reduced.headlineTempC, full.headlineTempC, "\(mode)")
            XCTAssertEqual(reduced.averageCPUTempC, full.averageCPUTempC)
            XCTAssertEqual(reduced.peakTempC, full.peakTempC)
            XCTAssertEqual(reduced.gpuTempC, full.gpuTempC)
            XCTAssertEqual(reduced.socTempC, full.socTempC)
        }
    }

    func testComputeOnlyReadKeepsTheDetailsOfTheLastFullRead() {
        let sensors = mixedSensors()
        let collector = sensors.makeCollector()

        // Nothing to keep yet, so the first read is full whatever is asked for
        let first = collector.collect(headlineMode: .peak, batteryTempC: nil, computeOnly: true)
        XCTAssertEqual(sensors.lastRead, sensors.names)
        XCTAssertEqual(first.sensors.count, 13)

        sensors.shift(by: 4)
        let reduced = collector.collect(headlineMode: .peak, batteryTempC: nil, computeOnly: true)
        XCTAssertEqual(reduced.headlineTempC!, 75.2, accuracy: 0.001)
        XCTAssertEqual(reduced.sensors, first.sensors)
        XCTAssertEqual(reduced.ssdTempC, 91)
        XCTAssertEqual(reduced.batteryTempC, 34)

        let full = collector.collect(headlineMode: .peak, batteryTempC: nil)
        XCTAssertEqual(full.sensors.count, 13)
        XCTAssertEqual(full.ssdTempC, 95)
        XCTAssertEqual(full.batteryTempC, 38)
    }

    func testWithoutComputeSensorsEverythingIsStillRead() {
        for mode in HeadlineTempMode.allCases {
            let sensors = FakeSensors(hid: [("NAND CH0 temp", 41.0), ("gas gauge battery", 34.0)], smc: [("TaLP", 38.0)])
            let collector = sensors.makeCollector()
            _ = collector.collect(headlineMode: mode, batteryTempC: nil)

            sensors.shift(by: 5)
            let snapshot = collector.collect(headlineMode: mode, batteryTempC: nil, computeOnly: true)
            XCTAssertEqual(sensors.lastRead, sensors.names)
            XCTAssertEqual(snapshot.headlineTempC, 46)
            XCTAssertEqual(snapshot.ssdTempC, 46)
            XCTAssertEqual(snapshot.batteryTempC, 39)
        }
    }

    func testComputeSensorsThatComeAndGo() {
        let sensors = mixedSensors()
        let collector = sensors.makeCollector()

        // A core that is powered down reports 0 and is missing from the full list, but must count once it is back
        sensors.smc[0].celsius = 0
        _ = collector.collect(headlineMode: .peak, batteryTempC: nil)
        sensors.smc[0].celsius = 88
        XCTAssertEqual(collector.collect(headlineMode: .peak, batteryTempC: nil, computeOnly: true).headlineTempC, 88)

        // If none of them answers, the headline comes from the other sensors, as in a full read
        sensors.hid = sensors.hid.map { ($0.name, computeNames.contains($0.name) ? 0 : $0.celsius) }
        sensors.smc = sensors.smc.map { ($0.key, computeNames.contains($0.key) ? 0 : $0.celsius) }
        XCTAssertEqual(collector.collect(headlineMode: .peak, batteryTempC: nil, computeOnly: true).headlineTempC, 101)
    }

    func testRepeatedSMCReadMatchesTheFirstOne() throws {
        let client = SMCClient()
        guard let first = client.readKey("#KEY") else {
            throw XCTSkip("This machine has no readable SMC")
        }
        // The number of keys is constant, so the one-call read has to return the very same bytes
        for _ in 0..<2 {
            let again = client.readKey("#KEY")
            XCTAssertEqual(again?.dataType, first.dataType)
            XCTAssertEqual(again?.dataSize, first.dataSize)
            XCTAssertEqual(again?.bytes, first.bytes)
            client.close()
        }
    }

    @MainActor
    private func makeEngine(_ sensors: FakeSensors) -> TelemetryEngine {
        let suiteName = "com.macstats.tests.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults.standard.removePersistentDomain(forName: suiteName) }
        let settings = AppSettings(defaults: UserDefaults(suiteName: suiteName)!, hasBattery: true, fanCount: 0)
        settings.highTempAlertEnabled = false
        return TelemetryEngine(settings: settings, thermalCollector: sensors.makeCollector())
    }

    @MainActor
    func testPollsWhilePopupIsClosedAndOpen() {
        let sensors = mixedSensors()
        let engine = makeEngine(sensors)

        var pollTimes: [Date] = []
        let timeSink = engine.$snapshot.dropFirst().sink { pollTimes.append($0.timestamp) }
        defer { timeSink.cancel() }

        /// Returns the sensors that were read by the one poll that `start` causes.
        func sensorsRead(startedBy start: () -> Void) -> Set<String> {
            let done = expectation(description: "poll")
            let sink = engine.$diskWriteHistory.dropFirst().first().sink { _ in done.fulfill() }
            defer { sink.cancel() }
            start()
            wait(for: [done], timeout: 30)
            return sensors.lastRead
        }

        XCTAssertFalse(engine.isPopupVisible)
        XCTAssertEqual(sensorsRead { engine.pollOnce() }, sensors.names, "The first poll is a full one")
        XCTAssertEqual(sensorsRead { engine.pollOnce() }, computeNames)
        XCTAssertEqual(engine.snapshot.thermal.sensors.count, sensors.names.count)
        // Every poll lists processes: with older lists, a new process would show 0% when the popup opens.
        // The first list has nothing to compare with and is all 0%, so this cannot be a copy of it
        XCTAssertTrue(engine.snapshot.cpu.topProcesses.contains { $0.cpuPercent > 0 })
        // The timer never runs here, so this poll can only come from opening the popup
        XCTAssertEqual(sensorsRead { engine.isPopupVisible = true }, sensors.names)
        XCTAssertEqual(sensorsRead { engine.pollOnce() }, sensors.names)
        engine.isPopupVisible = false
        XCTAssertEqual(sensorsRead { engine.pollOnce() }, computeNames)

        // Copy diagnostics asks for a full poll, because the last one may be from hours ago
        sensors.shift(by: 4)
        var exported: SystemSnapshot?
        XCTAssertEqual(sensorsRead { engine.pollOnce(full: true) { exported = $0 } }, sensors.names)
        XCTAssertEqual(exported?.timestamp, engine.snapshot.timestamp)
        XCTAssertEqual(
            exported?.thermal.sensors.map(\.celsius).sorted(),
            (sensors.hid.map(\.celsius) + sensors.smc.map(\.celsius)).sorted()
        )
        XCTAssertEqual(exported?.thermal.batteryTempC, 38)
        XCTAssertEqual(exported?.disk.ssdTemperatureC, 95)
        XCTAssertEqual(sensorsRead { engine.pollOnce() }, computeNames)

        for history in [
            engine.thermalHistory, engine.cpuHistory, engine.memoryHistory, engine.gpuHistory, engine.batteryWattsHistory,
            engine.powerHistory, engine.netDownHistory, engine.netUpHistory, engine.diskReadHistory, engine.diskWriteHistory
        ] {
            XCTAssertEqual(history.count, 7, "Every poll adds one point to every history")
        }
        // Closer than 0.1 s apart, network and disk rates would read as zero
        for (earlier, later) in zip(pollTimes, pollTimes.dropFirst()) {
            XCTAssertGreaterThan(later.timeIntervalSince(earlier), 0.1)
        }
    }

    @MainActor
    func testPollWaitsForTheSettingsWhileTheMainThreadIsBusy() {
        let engine = makeEngine(mixedSensors())
        engine.settings.headlineTempMode = .average
        let done = expectation(description: "poll")
        engine.pollOnce { _ in done.fulfill() }
        // Polls used to go on after 0.5 s, with the default settings and so with the peak temperature
        Thread.sleep(forTimeInterval: 0.7)
        wait(for: [done], timeout: 30)

        let thermal = engine.snapshot.thermal
        XCTAssertNotEqual(thermal.averageCPUTempC, thermal.peakTempC)
        XCTAssertEqual(thermal.headlineTempC, thermal.averageCPUTempC)
    }
}
