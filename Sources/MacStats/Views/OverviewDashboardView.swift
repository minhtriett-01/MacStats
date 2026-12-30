import SwiftUI
import MacStatsCore

struct OverviewDashboardView: View {
    @ObservedObject var engine: TelemetryEngine
    @ObservedObject var settings: AppSettings
    @Binding var selectedTab: PopoverTab

    private var snap: SystemSnapshot { engine.snapshot }
    private var unit: TemperatureUnit { settings.temperatureUnit }

    var body: some View {
        VStack(spacing: 10) {
            if settings.isMonitoringEnabled(.thermal) {
                thermalHeroCard
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                if settings.isMonitoringEnabled(.cpu) {
                    cpuCard
                }
                if settings.isMonitoringEnabled(.memory) {
                    memoryCard
                }
                if settings.isMonitoringEnabled(.gpu) {
                    gpuCard
                }
                if settings.isMonitoringEnabled(.fan) {
                    fanCard
                }
                if settings.isMonitoringEnabled(.battery) {
                    batteryCard
                }
                if settings.isMonitoringEnabled(.power) {
                    powerCard
                }
                if settings.isMonitoringEnabled(.network) {
                    networkCard
                }
                if settings.isMonitoringEnabled(.disk) {
                    diskCard
                }
            }
        }
    }

    private var thermalHeroCard: some View {
        let thermal = snap.thermal
        let color = ThermalPalette.color(forCelsius: thermal.headlineTempC)
        let stateText = thermalLevelLabel(thermal.thermalLevel)

        return Button {
            selectedTab = .thermal
        } label: {
            GlassCard(padding: 12, cornerRadius: 12) {
                HStack(spacing: 14) {
                    ThermalGaugeView(
                        celsius: thermal.headlineTempC,
                        unit: unit,
                        size: 86,
                        lineWidth: 7,
                        caption: stateText
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label(settings.t(.thermalTitle), systemImage: "thermometer.medium")
                                .font(.system(size: 13.5, weight: .semibold))
                            Spacer()
                            BadgePill(
                                text: thermal.isThrottling ? settings.t(.throttlingActive) : "\(thermal.cpuSpeedLimit)%",
                                symbol: thermal.isThrottling ? "exclamationmark.triangle.fill" : "bolt.fill",
                                color: thermal.isThrottling ? .orange : .green
                            )
                        }

                        HStack(spacing: 6) {
                            StatMiniTile(
                                label: settings.t(.thermalPeak),
                                value: MPFormat.temp(thermal.peakTempC, unit: unit),
                                color: ThermalPalette.color(forCelsius: thermal.peakTempC)
                            )
                            StatMiniTile(
                                label: settings.t(.thermalAverage),
                                value: MPFormat.temp(thermal.averageCPUTempC, unit: unit)
                            )
                            StatMiniTile(
                                label: "SoC",
                                value: MPFormat.temp(thermal.socTempC, unit: unit)
                            )
                        }

                        SparklineChart(
                            values: engine.thermalHistory,
                            color: color,
                            minY: 25,
                            maxY: max(75, (engine.thermalHistory.max() ?? 60) + 10),
                            height: 28
                        )
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var cpuCard: some View {
        Button { selectedTab = .cpu } label: {
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    SectionHeaderLabel(title: settings.t(.moduleCPU), symbol: "cpu")
                    HStack(alignment: .firstTextBaseline) {
                        Text(MPFormat.percent(snap.cpu.totalPercent))
                            .font(.system(size: 23, weight: .semibold))
                            .monospacedDigit()
                        Spacer()
                        Text("\(engine.systemInfo.logicalCores)c")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    SparklineChart(
                        values: engine.cpuHistory,
                        color: ThermalPalette.cpuAccent,
                        maxY: 100,
                        height: 30
                    )
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var memoryCard: some View {
        let pColor = ThermalPalette.pressureColor(snap.memory.pressure)
        return Button { selectedTab = .memory } label: {
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    SectionHeaderLabel(title: settings.t(.moduleMemory), symbol: "memorychip")
                    HStack(alignment: .firstTextBaseline) {
                        Text(MPFormat.percent(snap.memory.usedPercent))
                            .font(.system(size: 23, weight: .semibold))
                            .monospacedDigit()
                        Spacer()
                        Text(MPFormat.bytes(snap.memory.usedBytes))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    SparklineChart(
                        values: engine.memoryHistory,
                        color: pColor == .green ? ThermalPalette.memoryAccent : pColor,
                        maxY: 100,
                        height: 30
                    )
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var gpuCard: some View {
        Button { selectedTab = .gpu } label: {
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    SectionHeaderLabel(title: settings.t(.moduleGPU), symbol: "display")
                    HStack(alignment: .firstTextBaseline) {
                        Text(MPFormat.percent(snap.gpu.deviceUtilization))
                            .font(.system(size: 23, weight: .semibold))
                            .monospacedDigit()
                        Spacer()
                        if let t = snap.gpu.temperatureC {
                            Text(MPFormat.temp(t, unit: unit))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(ThermalPalette.color(forCelsius: t))
                                .monospacedDigit()
                        }
                    }
                    SparklineChart(
                        values: engine.gpuHistory,
                        color: ThermalPalette.gpuAccent,
                        maxY: 100,
                        height: 30
                    )
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var fanCard: some View {
        Button { selectedTab = .fan } label: {
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    SectionHeaderLabel(title: settings.t(.moduleFan), symbol: "fanblades")
                    if snap.fan.isFanless {
                        Text("0 RPM")
                            .font(.system(size: 22, weight: .semibold))
                            .monospacedDigit()
                        Spacer(minLength: 2)
                        BadgePill(
                            text: settings.t(.fanlessPassiveBadge),
                            symbol: "leaf.fill",
                            color: .mint
                        )
                    } else if let maxFan = snap.fan.fans.max(by: { $0.currentRPM < $1.currentRPM }) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(Int(maxFan.currentRPM.rounded()))")
                                .font(.system(size: 23, weight: .semibold))
                                .monospacedDigit()
                            Text("RPM")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        MetricBarRow(
                            label: maxFan.mode == .manual ? settings.t(.fanModeManual) : settings.t(.fanModeAuto),
                            valueText: "\(snap.fan.fans.count) fan",
                            fraction: maxFan.speedPercent / 100.0,
                            color: maxFan.mode == .manual ? .orange : ThermalPalette.fanAccent
                        )
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var batteryCard: some View {
        let batt = snap.battery
        return Button { selectedTab = .battery } label: {
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    SectionHeaderLabel(
                        title: settings.t(.moduleBattery),
                        symbol: batt.isCharging ? "battery.100.bolt" : "battery.75"
                    )
                    if batt.hasBattery {
                        HStack(alignment: .firstTextBaseline) {
                            Text(MPFormat.percent(batt.chargePercent))
                                .font(.system(size: 23, weight: .semibold))
                                .monospacedDigit()
                            Spacer()
                            Text(
                                batt.timeRemainingMinutes.map {
                                    MPFormat.duration(minutes: $0, language: settings.resolvedLanguage)
                                } ?? batteryStateLabel(batt)
                            )
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(batt.isCharging || batt.isFullyCharged ? .green : .secondary)
                            .monospacedDigit()
                            .lineLimit(1)
                        }
                        MetricBarRow(
                            label: settings.t(.batteryHealth),
                            valueText: MPFormat.percent(batt.healthPercent),
                            fraction: batt.chargePercent / 100.0,
                            color: batt.chargePercent <= 15 ? .red : ThermalPalette.batteryAccent
                        )
                    } else {
                        Text("AC")
                            .font(.system(size: 21, weight: .semibold))
                        BadgePill(text: settings.t(.batteryOnPower), symbol: "powerplug.fill", color: .green)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var powerCard: some View {
        let pwr = snap.power
        return Button { selectedTab = .power } label: {
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    SectionHeaderLabel(title: settings.t(.modulePower), symbol: "bolt.fill")
                    HStack(alignment: .firstTextBaseline) {
                        Text(pwr.headlineWatts.map { MPFormat.watts($0) } ?? "-- W")
                            .font(.system(size: 23, weight: .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                        Spacer()
                        if let adapter = pwr.adapterWatts, pwr.isPluggedIn {
                            Text("\(adapter)W")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    SparklineChart(
                        values: engine.powerHistory,
                        color: .yellow,
                        height: 30
                    )
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func batteryStateLabel(_ batt: BatterySnapshot) -> String {
        if batt.isFullyCharged { return settings.t(.batteryFull) }
        if batt.isCharging { return settings.t(.batteryCharging) }
        return settings.t(.batteryDischarging)
    }

    private var networkCard: some View {
        let net = snap.network
        return Button { selectedTab = .network } label: {
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    SectionHeaderLabel(
                        title: settings.t(.moduleNetwork),
                        symbol: net.isWiFi ? "wifi" : "network"
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text("↓")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(ThermalPalette.netDownAccent)
                            Text(MPFormat.rate(net.downloadBytesPerSec))
                                .font(.system(size: 15, weight: .semibold))
                                .monospacedDigit()
                        }
                        HStack(spacing: 4) {
                            Text("↑")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(ThermalPalette.netUpAccent)
                            Text(MPFormat.rate(net.uploadBytesPerSec))
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    SparklineChart(
                        values: engine.netDownHistory,
                        color: ThermalPalette.netDownAccent,
                        secondaryValues: engine.netUpHistory,
                        secondaryColor: ThermalPalette.netUpAccent,
                        height: 22
                    )
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var diskCard: some View {
        let vol = snap.disk.primaryVolume
        return Button { selectedTab = .disk } label: {
            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    SectionHeaderLabel(title: settings.t(.moduleDisk), symbol: "internaldrive")
                    HStack(alignment: .firstTextBaseline) {
                        Text(vol.map { MPFormat.bytes($0.freeBytes) } ?? "--")
                            .font(.system(size: 21, weight: .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                        Spacer()
                        if let t = snap.disk.ssdTemperatureC {
                            Text(MPFormat.temp(t, unit: unit))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(ThermalPalette.color(forCelsius: t))
                                .monospacedDigit()
                        }
                    }
                    MetricBarRow(
                        label: settings.t(.diskFree),
                        valueText: vol.map { MPFormat.percent($0.usedPercent) } ?? "--",
                        fraction: (vol?.usedPercent ?? 0) / 100.0,
                        color: ThermalPalette.diskReadAccent
                    )
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func thermalLevelLabel(_ level: ThermalLevel) -> String {
        switch level {
        case .nominal: return settings.t(.thermalNominal)
        case .fair: return settings.t(.thermalFair)
        case .serious: return settings.t(.thermalSerious)
        case .critical: return settings.t(.thermalCritical)
        }
    }
}
