import SwiftUI
import MacStatsCore

struct GPUDetailView: View {
    @ObservedObject var engine: TelemetryEngine
    @ObservedObject var settings: AppSettings

    private var gpu: GPUSnapshot { engine.snapshot.gpu }

    var body: some View {
        VStack(spacing: 10) {
            GlassCard(padding: 12, cornerRadius: 12) {
                HStack(spacing: 14) {
                    ProgressRingView(
                        fraction: gpu.deviceUtilization / 100.0,
                        centerText: MPFormat.percent(gpu.deviceUtilization),
                        subText: "GPU",
                        color: ThermalPalette.gpuAccent,
                        size: 88,
                        lineWidth: 7.5
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        Text(gpu.name)
                            .font(.system(size: 15, weight: .semibold))
                            .lineLimit(2)

                        HStack(spacing: 6) {
                            if let cores = gpu.coreCount {
                                BadgePill(text: "\(cores) \(settings.t(.gpuCores))", symbol: "square.grid.2x2", color: ThermalPalette.gpuAccent)
                            }
                            if let temp = gpu.temperatureC {
                                BadgePill(
                                    text: MPFormat.temp(temp, unit: settings.temperatureUnit, decimals: 1),
                                    symbol: "thermometer.medium",
                                    color: ThermalPalette.color(forCelsius: temp)
                                )
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }
            }

            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderLabel(title: settings.t(.gpuHistory), symbol: "chart.xyaxis.line", trailing: MPFormat.percent(gpu.deviceUtilization))
                    SparklineChart(values: engine.gpuHistory, color: ThermalPalette.gpuAccent, maxY: 100, height: 68)
                }
            }

            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    MetricBarRow(label: settings.t(.gpuDevice), valueText: MPFormat.percent(gpu.deviceUtilization), fraction: gpu.deviceUtilization / 100.0, color: ThermalPalette.gpuAccent)
                    MetricBarRow(label: settings.t(.gpuRenderer), valueText: MPFormat.percent(gpu.rendererUtilization), fraction: gpu.rendererUtilization / 100.0, color: .blue)
                    MetricBarRow(label: settings.t(.gpuTiler), valueText: MPFormat.percent(gpu.tilerUtilization), fraction: gpu.tilerUtilization / 100.0, color: .purple)

                    if gpu.memoryAllocatedBytes > 0 || gpu.memoryUsedBytes > 0 {
                        Divider().opacity(0.35)
                        HStack(spacing: 6) {
                            StatMiniTile(label: settings.t(.gpuMemoryInUse), value: MPFormat.bytes(gpu.memoryUsedBytes))
                            StatMiniTile(label: settings.t(.gpuMemoryAllocated), value: MPFormat.bytes(gpu.memoryAllocatedBytes))
                        }
                    }
                }
            }
        }
    }
}
