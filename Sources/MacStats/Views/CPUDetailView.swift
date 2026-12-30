import SwiftUI
import AppKit
import MacStatsCore

struct CPUDetailView: View {
    @ObservedObject var engine: TelemetryEngine
    @ObservedObject var settings: AppSettings

    private var cpu: CPUSnapshot { engine.snapshot.cpu }

    var body: some View {
        VStack(spacing: 10) {
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(settings.t(.cpuTitle))
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text(MPFormat.percent(cpu.totalPercent, decimals: 1))
                                .font(.system(size: 32, weight: .semibold))
                                .monospacedDigit()
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 3) {
                            Text(engine.systemInfo.chipName)
                                .font(.system(size: 12.5, weight: .semibold))
                            Text("\(engine.systemInfo.performanceCores)P · \(engine.systemInfo.efficiencyCores)E" + (engine.systemInfo.efficiencyCores == 0 ? " (\(engine.systemInfo.logicalCores))" : ""))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    }

                    // User / System / Idle stacked bar
                    GeometryReader { geo in
                        let w = geo.size.width
                        let userW = w * CGFloat(max(0, min(1, cpu.userPercent / 100.0)))
                        let sysW = w * CGFloat(max(0, min(1, cpu.systemPercent / 100.0)))
                        ZStack(alignment: .leading) {
                            Capsule(style: .continuous).fill(Color.primary.opacity(0.09))
                            HStack(spacing: 1) {
                                Rectangle().fill(ThermalPalette.cpuAccent).frame(width: userW)
                                Rectangle().fill(Color.orange).frame(width: sysW)
                            }
                            .clipShape(Capsule(style: .continuous))
                        }
                    }
                    .frame(height: 8)

                    HStack(spacing: 8) {
                        StatMiniTile(label: settings.t(.cpuUser), value: MPFormat.percent(cpu.userPercent, decimals: 1), color: ThermalPalette.cpuAccent)
                        StatMiniTile(label: settings.t(.cpuSystem), value: MPFormat.percent(cpu.systemPercent, decimals: 1), color: .orange)
                        StatMiniTile(label: settings.t(.cpuIdle), value: MPFormat.percent(cpu.idlePercent, decimals: 1))
                    }
                }
            }

            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderLabel(
                        title: settings.t(.cpuHistory),
                        symbol: "chart.xyaxis.line",
                        trailing: "\(settings.t(.cpuUptime)): \(MPFormat.uptime(cpu.uptimeSeconds, language: settings.resolvedLanguage))"
                    )
                    SparklineChart(
                        values: engine.cpuHistory,
                        color: ThermalPalette.cpuAccent,
                        maxY: 100,
                        height: 62
                    )
                    HStack {
                        Text("\(settings.t(.cpuLoadAverage)):")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text(String(format: "%.2f  ·  %.2f  ·  %.2f", cpu.loadAverage1, cpu.loadAverage5, cpu.loadAverage15))
                            .font(.system(size: 12.5, weight: .semibold))
                            .monospacedDigit()
                        Spacer()
                    }
                }
            }

            // Per-core grid
            if !cpu.cores.isEmpty {
                GlassCard(padding: 12, cornerRadius: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeaderLabel(title: settings.t(.cpuAllCores), symbol: "square.grid.3x3.fill", trailing: "\(cpu.cores.count)")
                        let colCount = cpu.cores.count <= 8 ? max(4, cpu.cores.count) : (cpu.cores.count <= 12 ? 6 : 8)
                        let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: colCount)
                        LazyVGrid(columns: columns, spacing: 6) {
                            ForEach(cpu.cores) { core in
                                VStack(spacing: 3) {
                                    Text(core.isEfficiency ? "E\(core.id + 1)" : "P\(core.id + 1)")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                    GeometryReader { geo in
                                        let h = geo.size.height
                                        let fillH = max(2, h * CGFloat(core.total / 100.0))
                                        ZStack(alignment: .bottom) {
                                            RoundedRectangle(cornerRadius: OSVisualStyle.isLiquidGlass ? 6 : 4, style: .continuous)
                                                .fill(Color.primary.opacity(0.08))
                                            RoundedRectangle(cornerRadius: OSVisualStyle.isLiquidGlass ? 6 : 4, style: .continuous)
                                                .fill(core.isEfficiency ? Color.teal : ThermalPalette.cpuAccent)
                                                .frame(height: fillH)
                                                .animation(.easeOut(duration: 0.25), value: fillH)
                                        }
                                    }
                                    .frame(height: 30)
                                    Text("\(Int(core.total.rounded()))%")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .monospacedDigit()
                                }
                            }
                        }
                    }
                }
            }

            // Top CPU processes
            if !cpu.topProcesses.isEmpty {
                GlassCard(padding: 12, cornerRadius: 12) {
                    VStack(alignment: .leading, spacing: 7) {
                        SectionHeaderLabel(title: settings.t(.topProcessesCPU), symbol: "list.bullet.rectangle")
                        ForEach(cpu.topProcesses) { proc in
                            ProcessRowView(
                                process: proc,
                                trailingText: MPFormat.percent(proc.cpuPercent, decimals: 1)
                            )
                        }
                    }
                }
            }
        }
    }
}

struct ProcessRowView: View {
    let process: ProcessMetric
    let trailingText: String

    var body: some View {
        HStack(spacing: 8) {
            if !process.path.isEmpty {
                Image(nsImage: iconForProcess(path: process.path))
                    .resizable()
                    .frame(width: 18, height: 18)
            } else {
                Image(systemName: "gearshape")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 18)
            }
            Text(process.name)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
            Spacer()
            Text(trailingText)
                .font(.system(size: 12.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    private func iconForProcess(path: String) -> NSImage {
        if let appRange = path.range(of: ".app/") {
            let bundlePath = String(path[..<appRange.upperBound]).dropLast()
            return NSWorkspace.shared.icon(forFile: String(bundlePath))
        }
        return NSWorkspace.shared.icon(forFile: path)
    }
}
