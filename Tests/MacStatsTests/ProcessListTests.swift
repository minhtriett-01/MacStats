import XCTest
@testable import MacStatsCore

final class ProcessListTests: XCTestCase {
    /// Every process this user may inspect, found without the app's own bridge. The return value of
    /// proc_listallpids() is ignored on purpose: misreading it is what hid most processes before.
    private func readablePIDs() -> Set<pid_t> {
        var pids = [pid_t](repeating: 0, count: 65_536)
        proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.stride))
        return Set(pids.filter { pid in
            var info = proc_taskinfo()
            let size = Int32(MemoryLayout<proc_taskinfo>.size)
            return pid > 0 && proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, size) == size
        })
    }

    func testCollectorListsEveryReadableProcess() {
        let collector = CPUCollector()
        // The second poll reuses the buffer of the first one.
        for poll in 1...2 {
            let listed = collector.collect(performanceCoreCount: 1, efficiencyCoreCount: 0).processes.map(\.id)
            let readable = readablePIDs()
            let found = readable.intersection(listed)

            // Not 100%: processes can start or exit between the two listings.
            XCTAssertGreaterThanOrEqual(
                Double(found.count), Double(readable.count) * 0.9,
                "Poll \(poll) listed \(found.count) of \(readable.count) processes"
            )
            XCTAssertTrue(listed.contains(getpid()), "Poll \(poll) missed the test process itself")
            XCTAssertEqual(Set(listed).count, listed.count, "Poll \(poll) listed a process twice")
        }
    }

    func testTopListsIncludeExecutablePaths() {
        let (cpu, processes) = CPUCollector().collect(performanceCoreCount: 1, efficiencyCoreCount: 0)
        XCTAssertTrue(cpu.topProcesses.contains { !$0.path.isEmpty })

        let memory = MemoryCollector().collect(processes: processes.filter { $0.id == getpid() })
        XCTAssertEqual(memory.topProcesses.map(\.id), [getpid()])
        XCTAssertTrue(memory.topProcesses.allSatisfy { FileManager.default.isExecutableFile(atPath: $0.path) })
    }
}
