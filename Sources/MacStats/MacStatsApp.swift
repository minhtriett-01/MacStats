import AppKit
import Foundation
import MacStatsCore

@main
struct MacStatsEntry {
    struct DiagnosticsPayload: Codable {
        let systemInfo: SystemInfo
        let snapshot: SystemSnapshot
    }

    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())

        if let idx = args.firstIndex(of: "--smc-fan-control") {
            let subArgs = Array(args[(idx + 1)...])
            let code = FanController.runCLICommand(args: subArgs)
            exit(code)
        }

        if args.contains("--diagnostics") {
            let result = TelemetryEngine.runDiagnosticsSnapshot()
            let payload = DiagnosticsPayload(systemInfo: result.info, snapshot: result.snapshot)
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            encoder.dateEncodingStrategy = .iso8601
            if let data = try? encoder.encode(payload), let json = String(data: data, encoding: .utf8) {
                print(json)
                exit(0)
            } else {
                fputs("Failed to encode diagnostics JSON.\n", stderr)
                exit(1)
            }
        }

        MainActor.assumeIsolated {
            let app = NSApplication.shared
            let delegate = AppDelegate()
            app.delegate = delegate
            app.run()
        }
    }
}
