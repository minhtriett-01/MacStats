import SwiftUI
import MacStatsCore

struct PowerDetailView: View {
    @ObservedObject var engine: TelemetryEngine
    @ObservedObject var settings: AppSettings

    private var power: PowerSnapshot { engine.snapshot.power }
    private let accent = Color(red: 0.96, green: 0.68, blue: 0.14)

    private var sourceBadge: (text: String, symbol: String, color: Color) {
        if power.isFromBatteryFallback {
            return (settings.t(.powerBatteryDraw), "battery.75", .orange)
        }
        if power.systemTotalWatts == nil && power.dcInWatts != nil {
            return (settings.t(.powerDCIn), "powerplug.fill", accent)
        }
        return (settings.t(.powerSystemTotal), "bolt.fill", accent)
    }

    private var headlineWattsText: String {
        power.headlineWatts.map { MPFormat.watts($0) } ?? "-- W"
    }

    var body: some View {
        VStack(spacing: 10) {
            // Hero Power Card
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(settings.t(.powerTitle))
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.secondary)
                            Text(headlineWattsText)
                                .font(.system(size: 30, weight: .semibold))
                                .monospacedDigit()
                                .lineLimit(1)
                        }

                        Spacer()

                        let badge = sourceBadge
                        BadgePill(
                            text: badge.text,
                            symbol: badge.symbol,
                            color: badge.color
                        )
                    }

                    if power.isFromBatteryFallback {
                        HStack(spacing: 6) {
                            Image(systemName: "info.circle")
                                .font(.system(size: 12, weight: .medium))
                            Text(settings.t(.powerFallbackBattery))
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(.secondary)
                    }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        StatMiniTile(
                            label: settings.t(.powerSystemTotal),
                            value: power.systemTotalWatts.map { MPFormat.watts($0) } ?? "--",
                            color: power.systemTotalWatts != nil ? accent : .secondary
                        )
                        StatMiniTile(
                            label: settings.t(.powerDCIn),
                            value: power.dcInWatts.map { MPFormat.watts($0) } ?? "--"
                        )
                        StatMiniTile(
                            label: settings.t(.powerBatteryDraw),
                            value: MPFormat.watts(power.batteryWatts, showSign: true),
                            color: power.isCharging ? .green : .primary
                        )
                        if let adapterWatts = power.adapterWatts {
                            StatMiniTile(
                                label: settings.t(.batteryAdapter),
                                value: "\(adapterWatts) W"
                            )
                        }
                    }
                }
            }

            // Power History Graph
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderLabel(
                        title: settings.t(.powerHistory),
                        symbol: "bolt.circle",
                        trailing: headlineWattsText
                    )
                    SparklineChart(
                        values: engine.powerHistory,
                        color: .yellow,
                        height: 60
                    )
                }
            }

            // Grouped SMC Power Sensors
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderLabel(
                        title: settings.t(.powerSensors),
                        symbol: "sensor.tag.radiowaves.forward",
                        trailing: L10n.format(.sensorsDetected, language: settings.resolvedLanguage, power.sensors.count)
                    )

                    if power.sensors.isEmpty {
                        Text(settings.t(.powerNoSensors))
                            .font(.system(size: 12.5))
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 8)
                    } else {
                        let grouped = power.groupedSensors
                        let lastCategory = grouped.last?.category
                        let maxWatts = max(1.0, power.sensors.map(\.watts).max() ?? 1.0)

                        LazyVStack(alignment: .leading, spacing: 8) {
                            ForEach(grouped, id: \.category) { group in
                                LazyVStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        Text(settings.t(group.category.labelKey))
                                            .font(.system(size: 12.5, weight: .semibold))
                                        Spacer()
                                        if let groupMax = group.readings.map(\.watts).max() {
                                            Text(MPFormat.watts(groupMax))
                                                .font(.system(size: 12, weight: .semibold))
                                                .foregroundStyle(accent)
                                                .monospacedDigit()
                                        }
                                    }
                                    .padding(.vertical, 2)

                                    ForEach(group.readings) { sensor in
                                        MetricBarRow(
                                            label: sensor.displayName,
                                            valueText: MPFormat.watts(sensor.watts),
                                            fraction: max(0.04, min(1.0, sensor.watts / maxWatts)),
                                            color: accent,
                                            barHeight: 4.5
                                        )
                                        .padding(.leading, 8)
                                    }
                                }

                                if group.category != lastCategory {
                                    Divider().opacity(0.35)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
