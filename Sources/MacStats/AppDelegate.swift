import AppKit
import Combine
import SwiftUI
import ServiceManagement
import MacStatsCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var settings: AppSettings!
    private var engine: TelemetryEngine!
    private var menuBarController: MenuBarController!
    private var settingsWindow: NSWindow?
    private var appearanceCancellable: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        settings = AppSettings()
        appearanceCancellable = settings.$appearance
            .sink { [weak self] mode in
                guard let self, let window = self.settingsWindow else { return }
                self.applyWindowAppearance(window, mode: mode)
            }
        engine = TelemetryEngine(settings: settings)
        menuBarController = MenuBarController(
            engine: engine,
            settings: settings,
            openSettings: { [weak self] in
                self?.showSettingsWindow()
            },
            quitApp: {
                NSApp.terminate(nil)
            }
        )

        engine.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine?.stop()
        if settings?.restoreFansOnQuit == true && FanController.shared.hasActiveManualOverride {
            _ = FanController.shared.resetAllFansToAuto()
        }
    }

    func showSettingsWindow() {
        if let window = settingsWindow {
            applyWindowAppearance(window)
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let contentView = SettingsView(
            settings: settings,
            engine: engine,
            onToggleLaunchAtLogin: { [weak self] enabled in
                self?.setLaunchAtLogin(enabled) ?? nil
            }
        )
        let hosting = NSHostingController(rootView: contentView)
        let window = NSWindow(contentViewController: hosting)
        window.title = "MacStats"
        window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
        window.toolbarStyle = .unified
        window.titleVisibility = .visible
        window.toolbar = NSToolbar(identifier: "com.macstats.settings.toolbar")
        window.setContentSize(NSSize(width: 720, height: 520))
        window.center()
        window.isReleasedWhenClosed = false
        applyWindowAppearance(window)

        settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func applyWindowAppearance(_ window: NSWindow, mode: AppearanceMode? = nil) {
        switch mode ?? settings.appearance {
        case .system: window.appearance = nil
        case .light: window.appearance = NSAppearance(named: .aqua)
        case .dark: window.appearance = NSAppearance(named: .darkAqua)
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) -> String? {
        guard Bundle.main.bundlePath.hasSuffix(".app") else {
            return "Launch at Login requires running MacStats.app."
        }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}
