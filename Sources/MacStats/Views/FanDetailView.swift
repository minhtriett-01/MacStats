import SwiftUI
import MacStatsCore

struct FanDetailView: View {
    @ObservedObject var engine: TelemetryEngine
    @ObservedObject var settings: AppSettings

    @State private var sliderTargets: [Int: Double] = [:]
    @State private var isApplying = false
    @State private var errorMessage: String?

    private var fanSnapshot: FanSnapshot { engine.snapshot.fan }

    var body: some View {
        VStack(spacing: 10) {
            if fanSnapshot.isFanless {
                fanlessCard
            } else {
                if fanSnapshot.hasManualOverride {
                    GlassCard(padding: 12, cornerRadius: 12, tint: .orange) {
                        HStack {
                            Label(settings.t(.fanManualActiveBanner), systemImage: "exclamationmark.triangle.fill")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.orange)
                            Spacer()
                            Button {
                                applyResetAll()
                            } label: {
                                Text(settings.t(.fanResetAllAuto))
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.orange.opacity(0.18), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(isApplying)
                        }
                    }
                }

                ForEach(fanSnapshot.fans) { fan in
                    fanControlCard(fan)
                }

                if let errorMessage {
                    GlassCard(padding: 12, cornerRadius: 12, tint: .red) {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "info.circle.fill")
                                .foregroundStyle(.red)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(settings.t(.fanErrorTitle))
                                    .font(.system(size: 11, weight: .bold))
                                Text(errorMessage)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                    }
                }

                Text(settings.t(.fanAdminPromptNote))
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
        }
    }

    private var fanlessCard: some View {
        GlassCard(padding: 20, cornerRadius: 12) {
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.mint.opacity(0.14))
                        .frame(width: 58, height: 58)
                    Image(systemName: "leaf.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(.mint)
                }

                Text(settings.t(.fanlessTitle))
                    .font(.system(size: 16, weight: .semibold))

                Text(settings.t(.fanlessDescription))
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Divider().opacity(0.35)

                HStack(spacing: 8) {
                    StatMiniTile(
                        label: settings.t(.thermalPeak),
                        value: MPFormat.temp(engine.snapshot.thermal.peakTempC, unit: settings.temperatureUnit, decimals: 1),
                        color: ThermalPalette.color(forCelsius: engine.snapshot.thermal.peakTempC)
                    )
                    StatMiniTile(
                        label: settings.t(.cpuSpeedLimit),
                        value: "\(engine.snapshot.thermal.cpuSpeedLimit)%",
                        color: engine.snapshot.thermal.cpuSpeedLimit < 100 ? .orange : .green
                    )
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func fanControlCard(_ fan: FanInfo) -> some View {
        let minR = max(0, fan.minRPM)
        let maxR = max(minR + 100, fan.maxRPM)
        let targetBinding = Binding<Double>(
            get: { sliderTargets[fan.id] ?? max(minR, min(maxR, fan.targetRPM > 0 ? fan.targetRPM : fan.currentRPM)) },
            set: { sliderTargets[fan.id] = $0 }
        )

        return GlassCard(padding: 12, cornerRadius: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    SpinningFanIcon(rpm: fan.currentRPM, isManual: fan.mode == .manual)
                        .frame(width: 40, height: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(fan.name)
                                .font(.system(size: 14.5, weight: .semibold))
                            BadgePill(
                                text: fan.mode == .manual ? settings.t(.fanModeManual) : settings.t(.fanModeAuto),
                                color: fan.mode == .manual ? .orange : ThermalPalette.fanAccent
                            )
                        }
                        Text("\(settings.t(.fanRange)): \(Int(fan.minRPM)) – \(Int(fan.maxRPM)) RPM")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 0) {
                        Text("\(Int(fan.currentRPM.rounded()))")
                            .font(.system(size: 22, weight: .semibold))
                            .monospacedDigit()
                        Text("RPM")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }

                // Quick presets
                HStack(spacing: 5) {
                    ForEach(FanPreset.allCases) { preset in
                        Button {
                            applyPreset(preset, to: fan)
                        } label: {
                            Text(settings.t(preset.labelKey))
                                .font(.system(size: 12, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 7)
                                .background(
                                    Color.primary.opacity(0.06),
                                    in: RoundedRectangle(cornerRadius: OSVisualStyle.controlCornerRadius, style: .continuous)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(isApplying)
                    }
                }

                // Custom slider
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(settings.t(.fanTargetRPM))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(Int(targetBinding.wrappedValue.rounded())) RPM")
                            .font(.system(size: 12, weight: .semibold))
                            .monospacedDigit()
                    }
                    Slider(value: targetBinding, in: minR...maxR, step: 50)
                        .tint(fan.mode == .manual ? .orange : ThermalPalette.fanAccent)
                }

                HStack {
                    Button {
                        applyAuto(index: fan.id)
                    } label: {
                        Text(settings.t(.fanResetAuto))
                            .font(.system(size: 12.5, weight: .semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Color.primary.opacity(0.07), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isApplying)

                    Spacer()

                    Button {
                        applyRPM(index: fan.id, rpm: targetBinding.wrappedValue)
                    } label: {
                        Text(settings.t(.fanApply))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(ThermalPalette.fanAccent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(isApplying)
                }
            }
        }
    }

    private func applyPreset(_ preset: FanPreset, to fan: FanInfo) {
        if let frac = preset.fraction {
            let rpm = fan.minRPM + (fan.maxRPM - fan.minRPM) * frac
            sliderTargets[fan.id] = rpm
            applyRPM(index: fan.id, rpm: rpm)
        } else {
            applyAuto(index: fan.id)
        }
    }

    private func applyRPM(index: Int, rpm: Double) {
        isApplying = true
        errorMessage = nil
        Task.detached(priority: .userInitiated) {
            let result = FanController.shared.setFanTarget(index: index, rpm: rpm)
            await MainActor.run {
                isApplying = false
                if case .failure(let err) = result {
                    errorMessage = err.localizedDescription
                }
                engine.pollOnce()
            }
        }
    }

    private func applyAuto(index: Int) {
        isApplying = true
        errorMessage = nil
        Task.detached(priority: .userInitiated) {
            let result = FanController.shared.setFanAuto(index: index)
            await MainActor.run {
                isApplying = false
                if case .failure(let err) = result {
                    errorMessage = err.localizedDescription
                }
                engine.pollOnce()
            }
        }
    }

    private func applyResetAll() {
        isApplying = true
        errorMessage = nil
        Task.detached(priority: .userInitiated) {
            let result = FanController.shared.resetAllFansToAuto()
            await MainActor.run {
                isApplying = false
                if case .failure(let err) = result {
                    errorMessage = err.localizedDescription
                }
                engine.pollOnce()
            }
        }
    }
}

struct SpinningFanIcon: View {
    let rpm: Double
    let isManual: Bool
    @State private var angle: Double = 0

    var body: some View {
        ZStack {
            Circle()
                .fill((isManual ? Color.orange : ThermalPalette.fanAccent).opacity(0.15))
            Image(systemName: "fanblades.fill")
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(isManual ? Color.orange : ThermalPalette.fanAccent)
                .rotationEffect(.degrees(angle))
        }
        .onAppear {
            startRotation()
        }
        .onChange(of: rpm > 200) { _ in
            startRotation()
        }
    }

    private func startRotation() {
        guard rpm > 200 else { return }
        let speedDuration = max(0.35, min(2.4, 3000.0 / max(400, rpm)))
        withAnimation(.linear(duration: speedDuration).repeatForever(autoreverses: false)) {
            angle = 360
        }
    }
}
