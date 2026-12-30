import SwiftUI
import MacStatsCore

struct ThermalDetailView: View {
    @ObservedObject var engine: TelemetryEngine
    @ObservedObject var settings: AppSettings
    @State private var showSensorDetails = false
    @State private var collapsedCategories: Set<SensorCategory> = [.other]

    private var thermal: ThermalSnapshot { engine.snapshot.thermal }
    private var unit: TemperatureUnit { settings.temperatureUnit }

    var body: some View {
        VStack(spacing: 10) {
            // Hero Thermal & Throttling Card
            GlassCard(padding: 12, cornerRadius: 12) {
                HStack(spacing: 14) {
                    ThermalGaugeView(
                        celsius: thermal.headlineTempC,
                        unit: unit,
                        size: 86,
                        lineWidth: 7,
                        caption: levelText(thermal.thermalLevel)
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Text(settings.t(.thermalTitle))
                                .font(.system(size: 14.5, weight: .semibold))
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            BadgePill(
                                text: thermal.isThrottling ? settings.t(.throttlingActive) : settings.t(.noThrottling),
                                symbol: thermal.isThrottling ? "flame.fill" : "checkmark.seal.fill",
                                color: thermal.isThrottling ? .orange : .green
                            )
                        }

                        HStack(spacing: 6) {
                            StatMiniTile(
                                label: settings.t(.cpuSpeedLimit),
                                value: "\(thermal.cpuSpeedLimit)%",
                                color: thermal.cpuSpeedLimit < 100 ? .orange : .primary
                            )
                            StatMiniTile(
                                label: settings.t(.schedulerLimit),
                                value: "\(thermal.schedulerLimit)%",
                                color: thermal.schedulerLimit < 100 ? .orange : .primary
                            )
                        }
                    }
                }
            }

            // Key Temperatures 3x2 Summary Grid
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderLabel(
                        title: settings.t(.thermalSummary),
                        symbol: "thermometer.medium"
                    )

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 6),
                            GridItem(.flexible(), spacing: 6),
                            GridItem(.flexible(), spacing: 6)
                        ],
                        spacing: 6
                    ) {
                        summaryTile(label: settings.t(.thermalAverage), celsius: thermal.averageCPUTempC)
                        summaryTile(label: settings.t(.thermalPeak), celsius: thermal.peakTempC)
                        summaryTile(label: "GPU", celsius: thermal.gpuTempC)
                        summaryTile(label: "SoC", celsius: thermal.socTempC)
                        summaryTile(label: "SSD", celsius: thermal.ssdTempC)
                        summaryTile(label: settings.t(.moduleBattery), celsius: thermal.batteryTempC)
                    }
                }
            }

            // Compact Temperature History Graph
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderLabel(
                        title: settings.t(.temperatureHistory),
                        symbol: "chart.xyaxis.line",
                        trailing: MPFormat.temp(thermal.headlineTempC, unit: unit, decimals: 1)
                    )
                    SparklineChart(
                        values: engine.thermalHistory,
                        color: ThermalPalette.color(forCelsius: thermal.headlineTempC),
                        minY: 25,
                        maxY: max(75, (engine.thermalHistory.max() ?? 60) + 12),
                        height: 52
                    )
                }
            }

            // Expandable All Sensors Disclosure Card
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 0) {
                    Button {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                            showSensorDetails.toggle()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "sensor.tag.radiowaves.forward")
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            Text(
                                showSensorDetails
                                    ? settings.t(.thermalHideDetails)
                                    : L10n.format(.thermalShowDetails, language: settings.resolvedLanguage, thermal.sensors.count)
                            )
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: showSensorDetails ? "chevron.up" : "chevron.down")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        .frame(minHeight: 38)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if showSensorDetails {
                        Divider()
                            .opacity(0.35)
                            .padding(.vertical, 8)

                        if thermal.sensors.isEmpty {
                            Text(settings.t(.noSensorsFound))
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 4)
                        } else {
                            let grouped = thermal.groupedSensors
                            let lastCategory = grouped.last?.category
                            LazyVStack(alignment: .leading, spacing: 8) {
                                ForEach(grouped, id: \.category) { group in
                                    let isCollapsed = collapsedCategories.contains(group.category)
                                    LazyVStack(alignment: .leading, spacing: 6) {
                                        Button {
                                            withAnimation(.easeInOut(duration: 0.18)) {
                                                if isCollapsed {
                                                    collapsedCategories.remove(group.category)
                                                } else {
                                                    collapsedCategories.insert(group.category)
                                                }
                                            }
                                        } label: {
                                            HStack(spacing: 6) {
                                                Image(systemName: isCollapsed ? "chevron.right" : "chevron.down")
                                                    .font(.system(size: 10, weight: .semibold))
                                                    .foregroundStyle(.secondary)
                                                    .frame(width: 12)
                                                Text(settings.t(group.category.labelKey))
                                                    .font(.system(size: 13, weight: .semibold))
                                                Spacer()
                                                if let maxC = group.readings.map(\.celsius).max() {
                                                    Text(MPFormat.temp(maxC, unit: unit, decimals: 1))
                                                        .font(.system(size: 12.5, weight: .semibold))
                                                        .foregroundStyle(ThermalPalette.color(forCelsius: maxC))
                                                        .monospacedDigit()
                                                }
                                            }
                                            .padding(.vertical, 5)
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)

                                        if !isCollapsed {
                                            ForEach(group.readings) { sensor in
                                                MetricBarRow(
                                                    label: sensor.displayName,
                                                    valueText: MPFormat.temp(sensor.celsius, unit: unit, decimals: 1),
                                                    fraction: max(0.05, min(1.0, (sensor.celsius - 20.0) / 85.0)),
                                                    color: ThermalPalette.color(forCelsius: sensor.celsius),
                                                    barHeight: 4.5
                                                )
                                                .padding(.leading, 16)
                                            }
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

    private func summaryTile(label: String, celsius: Double?) -> some View {
        StatMiniTile(
            label: label,
            value: MPFormat.temp(celsius, unit: unit, decimals: 1),
            color: celsius != nil ? ThermalPalette.color(forCelsius: celsius) : .secondary
        )
    }

    private func levelText(_ level: ThermalLevel) -> String {
        switch level {
        case .nominal: return settings.t(.thermalNominal)
        case .fair: return settings.t(.thermalFair)
        case .serious: return settings.t(.thermalSerious)
        case .critical: return settings.t(.thermalCritical)
        }
    }
}
