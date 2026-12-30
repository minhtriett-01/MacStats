import SwiftUI
import AppKit
import MacStatsCore

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var engine: TelemetryEngine
    var onToggleLaunchAtLogin: (Bool) -> String?

    @State private var selectedSection: SettingsSection = .general
    @State private var launchError: String?
    @State private var copiedDiagnostics = false

    enum SettingsSection: String, CaseIterable, Identifiable {
        case general
        case menuBar
        case alerts
        case diagnostics

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .general: return "slider.horizontal.3"
            case .menuBar: return "menubar.rectangle"
            case .alerts: return "bell.badge.fill"
            case .diagnostics: return "info.circle.fill"
            }
        }

        var badgeColor: Color {
            switch self {
            case .general: return .blue
            case .menuBar: return .indigo
            case .alerts: return .orange
            case .diagnostics: return .gray
            }
        }

        var labelKey: L10nKey {
            switch self {
            case .general: return .settingsGeneral
            case .menuBar: return .settingsMenuBar
            case .alerts: return .settingsAlertsCooling
            case .diagnostics: return .settingsDiagnostics
            }
        }
    }

    var body: some View {
        NavigationSplitView {
            List(SettingsSection.allCases, selection: $selectedSection) { section in
                HStack(spacing: 8) {
                    sidebarBadge(for: section)
                    Text(settings.t(section.labelKey))
                        .font(.system(size: 13))
                        .lineLimit(1)
                }
                .padding(.vertical, 1)
                .tag(section)
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 195, ideal: 210, max: 230)
        } detail: {
            Form {
                switch selectedSection {
                case .general:
                    generalSections
                case .menuBar:
                    menuBarSections
                case .alerts:
                    alertsSections
                case .diagnostics:
                    diagnosticsSections
                }
            }
            .formStyle(.grouped)
            .navigationTitle(settings.t(selectedSection.labelKey))
        }
        .frame(minWidth: 700, idealWidth: 720, minHeight: 480, idealHeight: 520)
    }

    @ViewBuilder
    private var generalSections: some View {
        Section(settings.t(.settingsSectionAppearance)) {
            Picker(settings.t(.settingLanguage), selection: $settings.language) {
                Text(settings.t(.settingLanguageSystem)).tag(AppLanguage.system)
                Text(settings.t(.settingLanguageEN)).tag(AppLanguage.en)
                Text(settings.t(.settingLanguageVI)).tag(AppLanguage.vi)
            }

            Picker(settings.t(.settingTempUnit), selection: $settings.temperatureUnit) {
                Text("°C (Celsius)").tag(TemperatureUnit.celsius)
                Text("°F (Fahrenheit)").tag(TemperatureUnit.fahrenheit)
            }
            .pickerStyle(.segmented)

            Picker(settings.t(.settingHeadlineTemp), selection: $settings.headlineTempMode) {
                Text(settings.t(.thermalHeadlinePeak)).tag(HeadlineTempMode.peak)
                Text(settings.t(.thermalHeadlineAverage)).tag(HeadlineTempMode.average)
            }
            .pickerStyle(.segmented)

            Picker(settings.t(.settingRefreshInterval), selection: $settings.refreshInterval) {
                Text("1s").tag(1.0)
                Text("2s").tag(2.0)
                Text("3s").tag(3.0)
                Text("5s").tag(5.0)
            }

            Picker(settings.t(.settingAppearance), selection: $settings.appearance) {
                Text(settings.t(.settingAppearanceSystem)).tag(AppearanceMode.system)
                Text(settings.t(.settingAppearanceLight)).tag(AppearanceMode.light)
                Text(settings.t(.settingAppearanceDark)).tag(AppearanceMode.dark)
            }
            .pickerStyle(.segmented)
        }

        Section(settings.t(.settingsSectionStartup)) {
            Toggle(
                settings.t(.settingLaunchAtLogin),
                isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { newVal in
                        if let err = onToggleLaunchAtLogin(newVal) {
                            launchError = L10n.format(.settingsLaunchError, language: settings.resolvedLanguage, err)
                        } else {
                            launchError = nil
                            settings.launchAtLogin = newVal
                        }
                    }
                )
            )

            if let launchError {
                Text(launchError)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.orange)
            }
        }
    }

    @ViewBuilder
    private var menuBarSections: some View {
        Section {
            HStack(spacing: 8) {
                Color.clear
                    .frame(width: 18, height: 1)

                Text(settings.t(.settingModuleColumn))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(settings.t(.settingMonitorInBackground))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(width: 56, alignment: .center)

                Text(settings.t(.settingShowInMenuBar))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(width: 64, alignment: .center)

                Text(settings.t(.settingMenuBarStyle))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(width: 168, alignment: .leading)
            }

            ForEach(MetricModule.allCases) { module in
                HStack(spacing: 8) {
                    Image(systemName: module.sfSymbol)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 18)

                    Text(moduleDisplayName(module))
                        .font(.system(size: 13))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Toggle(settings.t(.settingMonitorInBackground), isOn: Binding(
                        get: { settings.isMonitoringEnabled(module) },
                        set: { settings.setMonitoringEnabled(module, enabled: $0) }
                    ))
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                    .accessibilityLabel(settings.t(.settingMonitorInBackground))
                    .frame(width: 56, alignment: .center)

                    Toggle(settings.t(.settingShowInMenuBar), isOn: Binding(
                        get: { settings.isShownInMenuBar(module) },
                        set: { settings.setShownInMenuBar(module, shown: $0) }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
                    .accessibilityLabel(settings.t(.settingShowInMenuBar))
                    .frame(width: 64, alignment: .center)

                    Picker("", selection: Binding(
                        get: { settings.style(for: module) },
                        set: { settings.setStyle($0, for: module) }
                    )) {
                        ForEach(MenuBarStyle.allCases) { style in
                            Text(settings.t(style.labelKey)).tag(style)
                        }
                    }
                    .labelsHidden()
                    .accessibilityLabel(settings.t(.settingMenuBarStyle))
                    .frame(width: 168)
                    .disabled(!settings.isShownInMenuBar(module))
                }
            }
        } footer: {
            Text(settings.t(.settingReorderHint))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var alertsSections: some View {
        Section(settings.t(.settingsSectionAlerts)) {
            Toggle(settings.t(.settingHighTempAlert), isOn: $settings.highTempAlertEnabled)

            if settings.highTempAlertEnabled {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(settings.t(.settingAlertThreshold))
                        Spacer()
                        Text(MPFormat.temp(settings.highTempThresholdC, unit: settings.temperatureUnit))
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(ThermalPalette.color(forCelsius: settings.highTempThresholdC))
                            .monospacedDigit()
                    }
                    Slider(value: $settings.highTempThresholdC, in: 65...100, step: 1)
                        .tint(ThermalPalette.color(forCelsius: settings.highTempThresholdC))
                }
            }
        }

        Section(settings.t(.settingsSectionCooling)) {
            Toggle(settings.t(.settingRestoreFansOnQuit), isOn: $settings.restoreFansOnQuit)
        }
    }

    @ViewBuilder
    private var diagnosticsSections: some View {
        Section {
            HStack(spacing: 14) {
                appIconView
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("MacStats")
                            .font(.system(size: 16, weight: .semibold))
                        Text("v1.0.1")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Text(settings.t(.aboutTagline))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 2)
        }

        Section {
            LabeledContent(settings.t(.settingHardwareInfo)) {
                Text("\(engine.systemInfo.modelIdentifier) · \(engine.systemInfo.chipName)")
                    .textSelection(.enabled)
            }
            LabeledContent(settings.t(.settingArchitecture)) {
                Text(engine.systemInfo.architecture)
                    .textSelection(.enabled)
            }
            LabeledContent(settings.t(.settingMacOSVersion)) {
                Text("\(engine.systemInfo.macOSMarketingName) (\(engine.systemInfo.macOSVersion))")
                    .textSelection(.enabled)
            }
            LabeledContent(settings.t(.settingVisualTheme)) {
                Text(OSVisualStyle.isTahoeLiquidGlass ? settings.t(.themeLiquidGlass) : settings.t(.themeFrostedGlass))
                    .textSelection(.enabled)
            }
            LabeledContent(settings.t(.settingCoolingType)) {
                Text(
                    engine.systemInfo.fanCount == 0
                        ? settings.t(.coolingPassive)
                        : L10n.format(.coolingActive, language: settings.resolvedLanguage, engine.systemInfo.fanCount)
                )
                .textSelection(.enabled)
            }
            LabeledContent(settings.t(.settingActiveSensors)) {
                Text("\(engine.snapshot.thermal.sensors.count)")
                    .monospacedDigit()
                    .textSelection(.enabled)
            }
        } header: {
            Text(settings.t(.settingsSectionSystem))
        } footer: {
            HStack {
                Spacer()
                Button {
                    // While the popup is closed, the current snapshot repeats older sensor values
                    engine.pollOnce(full: true) { copyDiagnosticsJSON(of: $0) }
                } label: {
                    Label(
                        copiedDiagnostics ? settings.t(.copied) : settings.t(.copyDiagnostics),
                        systemImage: copiedDiagnostics ? "checkmark.circle.fill" : "doc.on.doc"
                    )
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.top, 8)
        }
    }

    @ViewBuilder
    private var appIconView: some View {
        if let icon = NSApp.applicationIconImage {
            Image(nsImage: icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 48, height: 48)
        } else {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [.blue, .indigo],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(.white)
                )
                .frame(width: 48, height: 48)
        }
    }

    private func sidebarBadge(for section: SettingsSection) -> some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [section.badgeColor.opacity(0.9), section.badgeColor],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                Image(systemName: section.icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
            )
            .frame(width: 20, height: 20)
    }

    private func moduleDisplayName(_ module: MetricModule) -> String {
        switch module {
        case .battery:
            return "\(settings.t(module.labelKey)) (%)"
        case .power:
            return "\(settings.t(module.labelKey)) (W)"
        default:
            return settings.t(module.labelKey)
        }
    }

    private func copyDiagnosticsJSON(of snapshot: SystemSnapshot) {
        struct Payload: Codable {
            let systemInfo: SystemInfo
            let snapshot: SystemSnapshot
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(Payload(systemInfo: engine.systemInfo, snapshot: snapshot)),
              let json = String(data: data, encoding: .utf8) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(json, forType: .string)
        copiedDiagnostics = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            copiedDiagnostics = false
        }
    }
}
