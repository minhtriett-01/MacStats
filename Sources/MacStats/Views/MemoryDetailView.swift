import SwiftUI
import MacStatsCore

struct MemoryDetailView: View {
    @ObservedObject var engine: TelemetryEngine
    @ObservedObject var settings: AppSettings

    private var mem: MemorySnapshot { engine.snapshot.memory }
    private var pressureColor: Color { ThermalPalette.pressureColor(mem.pressure) }

    var body: some View {
        VStack(spacing: 10) {
            GlassCard(padding: 12, cornerRadius: 12) {
                HStack(spacing: 14) {
                    ProgressRingView(
                        fraction: mem.usedPercent / 100.0,
                        centerText: MPFormat.percent(mem.usedPercent),
                        subText: pressureText(mem.pressure),
                        color: pressureColor,
                        size: 88,
                        lineWidth: 7.5
                    )

                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Text(settings.t(.memoryTitle))
                                .font(.system(size: 14.5, weight: .semibold))
                            Spacer()
                            BadgePill(
                                text: MPFormat.bytes(mem.totalBytes, decimals: 0),
                                color: ThermalPalette.memoryAccent
                            )
                        }

                        // Segmented RAM bar
                        GeometryReader { geo in
                            let w = geo.size.width
                            let tot = Double(max(1, mem.totalBytes))
                            let appW = w * CGFloat(Double(mem.appBytes) / tot)
                            let wiredW = w * CGFloat(Double(mem.wiredBytes) / tot)
                            let compW = w * CGFloat(Double(mem.compressedBytes) / tot)
                            let cacheW = w * CGFloat(Double(mem.cachedBytes) / tot)
                            ZStack(alignment: .leading) {
                                Capsule(style: .continuous).fill(Color.primary.opacity(0.09))
                                HStack(spacing: 0.5) {
                                    Rectangle().fill(ThermalPalette.memoryAccent).frame(width: max(0, appW))
                                    Rectangle().fill(Color.orange).frame(width: max(0, wiredW))
                                    Rectangle().fill(Color.pink).frame(width: max(0, compW))
                                    Rectangle().fill(Color.cyan.opacity(0.65)).frame(width: max(0, cacheW))
                                }
                                .clipShape(Capsule(style: .continuous))
                            }
                        }
                        .frame(height: 8)

                        HStack(spacing: 6) {
                            StatMiniTile(label: settings.t(.memoryUsed), value: MPFormat.bytes(mem.usedBytes))
                            StatMiniTile(label: settings.t(.memoryFree), value: MPFormat.bytes(mem.freeBytes))
                        }
                    }
                }
            }

            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    let tot = Double(max(1, mem.totalBytes))
                    MetricBarRow(label: settings.t(.memoryApp), valueText: MPFormat.bytes(mem.appBytes), fraction: Double(mem.appBytes) / tot, color: ThermalPalette.memoryAccent)
                    MetricBarRow(label: settings.t(.memoryWired), valueText: MPFormat.bytes(mem.wiredBytes), fraction: Double(mem.wiredBytes) / tot, color: .orange)
                    MetricBarRow(label: settings.t(.memoryCompressed), valueText: MPFormat.bytes(mem.compressedBytes), fraction: Double(mem.compressedBytes) / tot, color: .pink)
                    MetricBarRow(label: settings.t(.memoryCached), valueText: MPFormat.bytes(mem.cachedBytes), fraction: Double(mem.cachedBytes) / tot, color: .cyan)
                    Divider().opacity(0.35)
                    MetricBarRow(
                        label: settings.t(.memorySwap),
                        valueText: mem.swapTotalBytes > 0
                            ? "\(MPFormat.bytes(mem.swapUsedBytes)) / \(MPFormat.bytes(mem.swapTotalBytes))"
                            : MPFormat.bytes(mem.swapUsedBytes),
                        fraction: mem.swapTotalBytes > 0 ? Double(mem.swapUsedBytes) / Double(mem.swapTotalBytes) : 0,
                        color: .yellow
                    )
                }
            }

            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    SectionHeaderLabel(title: settings.t(.memoryHistory), symbol: "chart.xyaxis.line", trailing: MPFormat.percent(mem.usedPercent))
                    SparklineChart(values: engine.memoryHistory, color: ThermalPalette.memoryAccent, maxY: 100, height: 52)
                }
            }

            if !mem.topProcesses.isEmpty {
                GlassCard(padding: 12, cornerRadius: 12) {
                    VStack(alignment: .leading, spacing: 7) {
                        SectionHeaderLabel(title: settings.t(.topProcessesMemory), symbol: "list.bullet.rectangle")
                        ForEach(mem.topProcesses) { proc in
                            ProcessRowView(process: proc, trailingText: MPFormat.bytes(proc.memoryBytes))
                        }
                    }
                }
            }
        }
    }

    private func pressureText(_ p: MemoryPressureLevel) -> String {
        switch p {
        case .normal: return settings.t(.memoryPressureNormal)
        case .warning: return settings.t(.memoryPressureWarning)
        case .critical: return settings.t(.memoryPressureCritical)
        }
    }
}
