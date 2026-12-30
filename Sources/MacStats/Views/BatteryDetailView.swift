import SwiftUI
import MacStatsCore

struct BatteryDetailView: View {
    @ObservedObject var engine: TelemetryEngine
    @ObservedObject var settings: AppSettings

    private var batt: BatterySnapshot { engine.snapshot.battery }

    var body: some View {
        VStack(spacing: 10) {
            if !batt.hasBattery {
                GlassCard(padding: 20, cornerRadius: 12) {
                    VStack(spacing: 12) {
                        Image(systemName: "powerplug.fill")
                            .font(.system(size: 28, weight: .semibold))
                            .foregroundStyle(.green)
                        Text(settings.t(.batteryDesktopTitle))
                            .font(.system(size: 16, weight: .semibold))
                        Text(settings.t(.batteryDesktopDesc))
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                }
            } else {
                GlassCard(padding: 12, cornerRadius: 12) {
                    HStack(spacing: 14) {
                        ProgressRingView(
                            fraction: batt.chargePercent / 100.0,
                            centerText: MPFormat.percent(batt.chargePercent),
                            subText: stateBadgeText,
                            color: ringColor,
                            size: 88,
                            lineWidth: 7.5
                        )

                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(settings.t(.batteryTitle))
                                    .font(.system(size: 14.5, weight: .semibold))
                                Spacer()
                                BadgePill(
                                    text: batt.isPluggedIn ? settings.t(.batteryOnPower) : settings.t(.batteryOnBattery),
                                    symbol: batt.isPluggedIn ? "bolt.fill" : "battery.75",
                                    color: batt.isPluggedIn ? .green : .secondary
                                )
                            }

                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                                StatMiniTile(
                                    label: settings.t(.batteryHealth),
                                    value: MPFormat.percent(batt.healthPercent, decimals: 1),
                                    color: batt.healthPercent < 80 ? .orange : .green
                                )
                                StatMiniTile(
                                    label: settings.t(.batteryCycles),
                                    value: "\(batt.cycleCount)"
                                )
                                StatMiniTile(
                                    label: batt.isCharging ? settings.t(.batteryTimeToFull) : settings.t(.batteryTimeLeft),
                                    value: batt.timeRemainingMinutes.map { MPFormat.duration(minutes: $0, language: settings.resolvedLanguage) } ?? "--"
                                )
                                StatMiniTile(
                                    label: settings.t(.batteryTemp),
                                    value: MPFormat.temp(batt.temperatureC, unit: settings.temperatureUnit, decimals: 1),
                                    color: ThermalPalette.color(forCelsius: batt.temperatureC)
                                )
                            }
                        }
                    }
                }

                GlassCard(padding: 12, cornerRadius: 12) {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                        StatMiniTile(
                            label: settings.t(.batteryVoltage),
                            value: String(format: "%.2f V", batt.voltageVolts)
                        )
                        StatMiniTile(
                            label: settings.t(.batteryCurrent),
                            value: String(format: "%.2f A", abs(batt.amperageAmps))
                        )
                        StatMiniTile(
                            label: settings.t(.batteryCapacity),
                            value: "\(batt.maxCapacityMAh) / \(batt.designCapacityMAh) mAh"
                        )
                        StatMiniTile(
                            label: stateBadgeText,
                            value: "\(batt.currentCapacityMAh) mAh",
                            color: ringColor
                        )
                        StatMiniTile(
                            label: settings.t(.batteryAdapter),
                            value: batt.adapterWatts.map { "\($0) W" } ?? "--"
                        )
                        StatMiniTile(
                            label: settings.t(.batteryOnPower),
                            value: batt.isPluggedIn ? settings.t(.enabled) : settings.t(.disabled),
                            color: batt.isPluggedIn ? .green : .secondary
                        )
                    }
                }
            }
        }
    }

    private var ringColor: Color {
        if batt.isCharging || batt.isFullyCharged { return .green }
        if batt.chargePercent <= 15 { return .red }
        if batt.chargePercent <= 30 { return .orange }
        return ThermalPalette.batteryAccent
    }

    private var stateBadgeText: String {
        if batt.isFullyCharged { return settings.t(.batteryFull) }
        if batt.isCharging { return settings.t(.batteryCharging) }
        return settings.t(.batteryDischarging)
    }
}
