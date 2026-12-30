import XCTest
@testable import MacStatsCore

final class CoreTopologyTests: XCTestCase {
    /// Device tree nodes for CPUs 0, 1, 2, ... with one cluster type letter each.
    private func nodes(_ clusterTypes: String) -> [[String: Any]] {
        clusterTypes.enumerated().map { id, type in
            ["logical-cpu-id": NSNumber(value: id), "cluster-type": Data("\(type)\0".utf8)]
        }
    }

    /// The label of each logical CPU, in the order the kernel reports them.
    private func labels(
        _ nodes: [[String: Any]],
        cpuCount: Int,
        efficiencyCoreCount: Int,
        isAppleSilicon: Bool = true
    ) -> String {
        let topology = CoreTopology(cpuNodes: nodes, isAppleSilicon: isAppleSilicon)
        return (0..<cpuCount).map {
            topology.isEfficiencyCore($0, cpuCount: cpuCount, efficiencyCoreCount: efficiencyCoreCount) ? "E" : "P"
        }.joined()
    }

    func testEachCPUGoesByItsOwnClusterType() {
        let m1 = "EEEEPPPP"
        let m1Pro = "EEPPPPPPPP"
        let m1Ultra = "EEPPPPPPPP" + "EEPPPPPPPP"
        let performanceFirst = "PPPPEEEE"

        // With a count of 0 the fallback would call every core P, so these answers come from the device tree
        for layout in [m1, m1Pro, m1Ultra, performanceFirst] {
            XCTAssertEqual(labels(nodes(layout), cpuCount: layout.count, efficiencyCoreCount: 0), layout)
        }

        // The logical id decides, not the order in which the registry returns the nodes
        XCTAssertEqual(labels(nodes(m1Ultra).reversed(), cpuCount: 20, efficiencyCoreCount: 0), m1Ultra)
    }

    func testMClustersAreNotEfficiencyCores() {
        // The second performance level counts 4 cores here, but they are not E cores
        XCTAssertEqual(labels(nodes("MMMMPP"), cpuCount: 6, efficiencyCoreCount: 4), "PPPPPP")
    }

    func testCPUsTheKernelDoesNotUseAreSkipped() {
        // Booted with cpus=6: the last two nodes have no logical id and the kernel reports 6 CPUs
        var limited = nodes("EEEEPPPP")
        limited[6]["logical-cpu-id"] = nil
        limited[7]["logical-cpu-id"] = nil
        XCTAssertEqual(labels(limited, cpuCount: 6, efficiencyCoreCount: 0), "EEEEPP")
    }

    func testNoDeviceTreeUsesFallback() {
        XCTAssertEqual(labels([], cpuCount: 8, efficiencyCoreCount: 4), "EEEEPPPP")
        XCTAssertEqual(labels([], cpuCount: 10, efficiencyCoreCount: 2), "EEPPPPPPPP")
        // A virtual machine reports a single performance level
        XCTAssertEqual(labels([], cpuCount: 3, efficiencyCoreCount: 0), "PPP")
        // Intel has no E cores, whatever count comes in
        XCTAssertEqual(labels([], cpuCount: 8, efficiencyCoreCount: 0, isAppleSilicon: false), "PPPPPPPP")
        XCTAssertEqual(labels([], cpuCount: 8, efficiencyCoreCount: 4, isAppleSilicon: false), "PPPPPPPP")
    }

    func testMalformedDeviceTreeUsesFallback() {
        // P first, the opposite of the fallback, so using any part of a broken tree would show
        let valid = nodes("PPPPEEEE")
        XCTAssertEqual(labels(valid, cpuCount: 8, efficiencyCoreCount: 4), "PPPPEEEE")

        func replacing(_ key: String, with value: Any?) -> [[String: Any]] {
            var broken = valid
            broken[5][key] = value
            return broken
        }

        let malformed: [(reason: String, nodes: [[String: Any]])] = [
            ("fewer CPUs than the kernel reports", Array(valid.dropLast())),
            ("nodes without properties", Array(repeating: [:], count: 8)),
            ("no cluster type", replacing("cluster-type", with: nil)),
            ("empty cluster type", replacing("cluster-type", with: Data())),
            ("unknown cluster type", replacing("cluster-type", with: Data("X\0".utf8))),
            ("cluster type is not data", replacing("cluster-type", with: NSNumber(value: 69))),
            ("no logical id", replacing("logical-cpu-id", with: nil)),
            ("logical id is not a number", replacing("logical-cpu-id", with: Data([5, 0, 0, 0]))),
            ("logical id out of range", replacing("logical-cpu-id", with: NSNumber(value: 50))),
            ("negative logical id", replacing("logical-cpu-id", with: NSNumber(value: -1))),
            ("two nodes with one logical id", valid + [valid[0]])
        ]
        for (reason, nodes) in malformed {
            XCTAssertEqual(labels(nodes, cpuCount: 8, efficiencyCoreCount: 4), "EEEEPPPP", reason)
        }
    }

    func testCollectorLabelsCoresByTopology() {
        // Compares with the topology of whatever machine runs the test, so it holds on any core layout
        let cores = CPUCollector().collect(performanceCoreCount: 4, efficiencyCoreCount: 4).snapshot.cores
        XCTAssertFalse(cores.isEmpty)
        for core in cores {
            let expected = CoreTopology.current.isEfficiencyCore(core.id, cpuCount: cores.count, efficiencyCoreCount: 4)
            XCTAssertEqual(core.isEfficiency, expected, "CPU \(core.id)")
        }
    }
}
