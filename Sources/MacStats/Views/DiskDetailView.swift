import SwiftUI
import MacStatsCore

struct DiskDetailView: View {
    @ObservedObject var engine: TelemetryEngine
    @ObservedObject var settings: AppSettings

    private var disk: DiskSnapshot { engine.snapshot.disk }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                GlassCard(padding: 12, cornerRadius: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(settings.t(.diskReadRate), systemImage: "arrow.down.doc.fill")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(ThermalPalette.diskReadAccent)
                        Text(MPFormat.rate(disk.readBytesPerSec))
                            .font(.system(size: 19, weight: .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }

                GlassCard(padding: 12, cornerRadius: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(settings.t(.diskWriteRate), systemImage: "arrow.up.doc.fill")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(ThermalPalette.diskWriteAccent)
                        Text(MPFormat.rate(disk.writeBytesPerSec))
                            .font(.system(size: 19, weight: .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }
            }

            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderLabel(
                        title: settings.t(.diskThroughputHistory),
                        symbol: "chart.xyaxis.line",
                        trailing: disk.ssdTemperatureC.map { "\(settings.t(.diskSSDTemp)): \(MPFormat.temp($0, unit: settings.temperatureUnit, decimals: 1))" }
                    )
                    SparklineChart(
                        values: engine.diskReadHistory,
                        color: ThermalPalette.diskReadAccent,
                        secondaryValues: engine.diskWriteHistory,
                        secondaryColor: ThermalPalette.diskWriteAccent,
                        height: 60
                    )
                }
            }

            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeaderLabel(title: settings.t(.diskVolumes), symbol: "internaldrive.fill")

                    ForEach(disk.volumes) { vol in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(systemName: vol.isInternal ? "internaldrive" : "externaldrive")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Text(vol.name)
                                    .font(.system(size: 13.5, weight: .semibold))
                                BadgePill(
                                    text: vol.isInternal ? settings.t(.diskInternal) : settings.t(.diskExternal),
                                    color: vol.isInternal ? ThermalPalette.diskReadAccent : .blue
                                )
                                Spacer()
                                Text(MPFormat.percent(vol.usedPercent))
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .monospacedDigit()
                            }

                            // Segmented capacity bar
                            GeometryReader { geo in
                                let w = geo.size.width
                                let tot = Double(max(1, vol.totalBytes))
                                let usedW = w * CGFloat(Double(vol.usedBytes) / tot)
                                let purgW = w * CGFloat(Double(vol.purgeableBytes) / tot)
                                ZStack(alignment: .leading) {
                                    Capsule(style: .continuous).fill(Color.primary.opacity(0.09))
                                    HStack(spacing: 0.5) {
                                        Rectangle()
                                            .fill(vol.usedPercent > 88 ? Color.orange : ThermalPalette.diskReadAccent)
                                            .frame(width: max(0, usedW))
                                        Rectangle()
                                            .fill(Color.yellow.opacity(0.65))
                                            .frame(width: max(0, purgW))
                                    }
                                    .clipShape(Capsule(style: .continuous))
                                }
                            }
                            .frame(height: 8)

                            HStack(spacing: 6) {
                                StatMiniTile(label: settings.t(.diskUsed), value: MPFormat.bytes(vol.usedBytes))
                                StatMiniTile(label: settings.t(.diskPurgeable), value: MPFormat.bytes(vol.purgeableBytes))
                                StatMiniTile(label: settings.t(.diskFree), value: MPFormat.bytes(vol.freeBytes))
                            }
                        }

                        if vol.id != disk.volumes.last?.id {
                            Divider().opacity(0.35)
                        }
                    }
                }
            }
        }
    }
}
