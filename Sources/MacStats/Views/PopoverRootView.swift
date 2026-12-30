import SwiftUI
import MacStatsCore

struct PopoverRootView: View {
    @ObservedObject var engine: TelemetryEngine
    @ObservedObject var settings: AppSettings
    @Binding var selectedTab: PopoverTab
    var openSettings: () -> Void
    var quitApp: () -> Void

    private var visibleTabs: [PopoverTab] {
        let modules = MetricModule.allCases.filter { settings.isMonitoringEnabled($0) }
        return [.overview] + modules.map(PopoverTab.init(module:))
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
                .padding(.horizontal, 14)
                .padding(.top, 8)
                .padding(.bottom, 8)

            tabStrip
                .padding(.bottom, 8)

            Divider()
                .opacity(0.4)

            ScrollView(.vertical, showsIndicators: true) {
                activeContent
                    .padding(10)
                    .animation(.easeOut(duration: 0.18), value: selectedTab)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()

            Divider()
                .opacity(0.4)

            footerBar
                .padding(.horizontal, 14)
                .padding(.top, 6)
                .padding(.bottom, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .adaptivePopoverBackdrop()
    }

    private var headerBar: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("MacStats")
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(engine.systemInfo.chipName)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            // Quick EN / VI toggle pill + Settings + Quit grouped for Liquid Glass cohesion
            AdaptiveGlassGroup(spacing: 6) {
                HStack(spacing: 6) {
                    Button {
                        settings.toggleLanguageQuick()
                    } label: {
                        Text(settings.resolvedLanguage == .vi ? "VI" : "EN")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 9)
                            .frame(minWidth: 36, minHeight: 28, maxHeight: 28)
                            .adaptiveHeaderControl(isCapsule: true)
                    }
                    .buttonStyle(.plain)
                    .help(settings.t(.menuSwitchLanguage))

                    Button {
                        openSettings()
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 28)
                            .adaptiveHeaderControl(isCapsule: false)
                    }
                    .buttonStyle(.plain)
                    .help(settings.t(.settings))

                    Button {
                        quitApp()
                    } label: {
                        Image(systemName: "power")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 30, height: 28)
                            .adaptiveHeaderControl(isCapsule: false)
                    }
                    .buttonStyle(.plain)
                    .help(settings.t(.quit))
                }
            }
        }
    }

    private var tabStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                AdaptiveGlassGroup(spacing: 4) {
                    HStack(spacing: 2) {
                        ForEach(visibleTabs) { tab in
                            let isSelected = selectedTab == tab
                            let label = tab == .overview
                                ? settings.t(.tabOverview)
                                : settings.t(tab.module!.labelKey)
                            let dotColor = statusDotColor(for: tab)

                            Button {
                                withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                                    selectedTab = tab
                                }
                            } label: {
                                Group {
                                    if isSelected {
                                        HStack(spacing: 4) {
                                            Image(systemName: tab.sfSymbol)
                                                .font(.system(size: 13, weight: .semibold))
                                            Text(label)
                                                .font(.system(size: 12, weight: .semibold))
                                                .lineLimit(1)
                                            if let dotColor {
                                                Circle()
                                                    .fill(dotColor)
                                                    .frame(width: 6, height: 6)
                                            }
                                        }
                                        .foregroundStyle(Color.primary)
                                        .padding(.horizontal, 8)
                                        .frame(height: 30)
                                    } else {
                                        ZStack(alignment: .topTrailing) {
                                            Image(systemName: tab.sfSymbol)
                                                .font(.system(size: 13.5, weight: .medium))
                                                .foregroundStyle(Color.secondary)
                                                .frame(width: 28, height: 30)
                                            if let dotColor {
                                                Circle()
                                                    .fill(dotColor)
                                                    .frame(width: 6, height: 6)
                                                    .offset(x: -2, y: 4)
                                            }
                                        }
                                    }
                                }
                                .adaptivePill(isSelected: isSelected, accent: .accentColor)
                                .contentShape(Capsule(style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .help(label)
                            .id(tab)
                        }
                    }
                    .padding(.horizontal, 10)
                }
            }
            .onChange(of: selectedTab) { newTab in
                withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                    proxy.scrollTo(newTab, anchor: .center)
                }
            }
        }
    }

    private func statusDotColor(for tab: PopoverTab) -> Color? {
        switch tab {
        case .thermal:
            let temp = engine.snapshot.thermal.headlineTempC ?? 0
            if temp >= 82 || engine.snapshot.thermal.isThrottling {
                return ThermalPalette.color(forCelsius: temp)
            }
            return nil
        case .fan:
            return engine.snapshot.fan.hasManualOverride ? .orange : nil
        case .memory:
            return engine.snapshot.memory.pressure == .normal ? nil : ThermalPalette.pressureColor(engine.snapshot.memory.pressure)
        default:
            return nil
        }
    }

    @ViewBuilder
    private var activeContent: some View {
        switch selectedTab {
        case .overview:
            OverviewDashboardView(engine: engine, settings: settings, selectedTab: $selectedTab)
        case .thermal:
            ThermalDetailView(engine: engine, settings: settings)
        case .cpu:
            CPUDetailView(engine: engine, settings: settings)
        case .memory:
            MemoryDetailView(engine: engine, settings: settings)
        case .gpu:
            GPUDetailView(engine: engine, settings: settings)
        case .fan:
            FanDetailView(engine: engine, settings: settings)
        case .battery:
            BatteryDetailView(engine: engine, settings: settings)
        case .power:
            PowerDetailView(engine: engine, settings: settings)
        case .network:
            NetworkDetailView(engine: engine, settings: settings)
        case .disk:
            DiskDetailView(engine: engine, settings: settings)
        }
    }

    private var footerBar: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color.green)
                .frame(width: 5.5, height: 5.5)
            Text(settings.t(.updatedJustNow))
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)

            Text("·")
                .foregroundStyle(.tertiary)

            Text("\(Int(settings.refreshInterval))s")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.tertiary)
                .monospacedDigit()

            Spacer()

            if engine.snapshot.fan.hasManualOverride {
                Button {
                    Task.detached(priority: .userInitiated) {
                        _ = FanController.shared.resetAllFansToAuto()
                        await MainActor.run { engine.pollOnce() }
                    }
                } label: {
                    BadgePill(text: settings.t(.fanResetAuto), symbol: "arrow.counterclockwise", color: .orange)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
