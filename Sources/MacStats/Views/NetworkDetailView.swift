import SwiftUI
import MacStatsCore

struct NetworkDetailView: View {
    @ObservedObject var engine: TelemetryEngine
    @ObservedObject var settings: AppSettings

    private var net: NetworkSnapshot { engine.snapshot.network }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                GlassCard(padding: 12, cornerRadius: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(settings.t(.networkDownload), systemImage: "arrow.down.circle.fill")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(ThermalPalette.netDownAccent)
                        Text(MPFormat.rate(net.downloadBytesPerSec))
                            .font(.system(size: 20, weight: .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                        Text("\(settings.t(.networkSessionTotal)): \(MPFormat.bytes(net.sessionDownloadBytes))")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }

                GlassCard(padding: 12, cornerRadius: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Label(settings.t(.networkUpload), systemImage: "arrow.up.circle.fill")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(ThermalPalette.netUpAccent)
                        Text(MPFormat.rate(net.uploadBytesPerSec))
                            .font(.system(size: 20, weight: .semibold))
                            .monospacedDigit()
                            .lineLimit(1)
                        Text("\(settings.t(.networkSessionTotal)): \(MPFormat.bytes(net.sessionUploadBytes))")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
            }

            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeaderLabel(
                        title: settings.t(.networkThroughputHistory),
                        symbol: "chart.xyaxis.line"
                    )
                    SparklineChart(
                        values: engine.netDownHistory,
                        color: ThermalPalette.netDownAccent,
                        secondaryValues: engine.netUpHistory,
                        secondaryColor: ThermalPalette.netUpAccent,
                        height: 64
                    )
                }
            }

            GlassCard(padding: 12, cornerRadius: 12) {
                VStack(alignment: .leading, spacing: 7) {
                    infoRow(
                        label: settings.t(.networkInterface),
                        value: "\(net.isWiFi ? settings.t(.networkWiFi) : settings.t(.networkEthernet)) (\(net.primaryInterface))"
                    )
                    if let ssid = net.wifiSSID {
                        infoRow(label: "SSID", value: ssid)
                    }
                    if let rssi = net.wifiRSSI {
                        infoRow(label: settings.t(.networkSignal), value: "\(rssi) dBm")
                    }
                    infoRow(label: settings.t(.networkLocalIP), value: net.localIPv4 ?? "--")

                    Divider().opacity(0.35)

                    HStack {
                        Text(settings.t(.networkPublicIP))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let pub = net.publicIP {
                            Text(pub)
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .textSelection(.enabled)
                        } else if engine.isFetchingPublicIP {
                            Text(settings.t(.networkLoading))
                                .font(.system(size: 12.5))
                                .foregroundStyle(.secondary)
                        } else {
                            Button {
                                engine.revealPublicIP()
                            } label: {
                                Text(settings.t(.networkRevealPublicIP))
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 5)
                                    .background(ThermalPalette.netDownAccent, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .textSelection(.enabled)
        }
    }
}
