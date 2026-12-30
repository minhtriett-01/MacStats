import AppKit
import SwiftUI
import Combine
import MacStatsCore

@MainActor
private final class PopoverTabState: ObservableObject {
    @Published var selectedTab: PopoverTab = .overview
}

private struct PopoverContentHost: View {
    @ObservedObject var tabState: PopoverTabState
    let engine: TelemetryEngine
    let settings: AppSettings
    let openSettings: () -> Void
    let quitApp: () -> Void

    var body: some View {
        PopoverRootView(
            engine: engine,
            settings: settings,
            selectedTab: $tabState.selectedTab,
            openSettings: openSettings,
            quitApp: quitApp
        )
    }
}

@MainActor
private final class MenuHostContainerView: NSView {
    private let hostingView: NSHostingView<PopoverContentHost>
    private var hoverTrackingArea: NSTrackingArea?

    init(frame: NSRect, rootView: PopoverContentHost) {
        let hosting = NSHostingView(rootView: rootView)
        hosting.sizingOptions = []
        hosting.translatesAutoresizingMaskIntoConstraints = false
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        hosting.layer?.masksToBounds = true
        if #available(macOS 14.0, *) {
            hosting.clipsToBounds = true
        }
        self.hostingView = hosting

        super.init(frame: frame)

        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.masksToBounds = true
        if #available(macOS 14.0, *) {
            clipsToBounds = true
        }

        addSubview(hosting)
        NSLayoutConstraint.activate([
            hosting.topAnchor.constraint(equalTo: topAnchor),
            hosting.bottomAnchor.constraint(equalTo: bottomAnchor),
            hosting.leadingAnchor.constraint(equalTo: leadingAnchor),
            hosting.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        ensureTrackingArea()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        hostingView.setFrameSize(newSize)
    }

    func ensureTrackingArea() {
        guard hoverTrackingArea == nil else { return }
        let area = makeTrackingArea()
        addTrackingArea(area)
        hoverTrackingArea = area
    }

    override func updateTrackingAreas() {
        if let existing = hoverTrackingArea {
            removeTrackingArea(existing)
        }
        let area = makeTrackingArea()
        addTrackingArea(area)
        hoverTrackingArea = area
        super.updateTrackingAreas()
    }

    private func makeTrackingArea() -> NSTrackingArea {
        NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
    }

    override func mouseEntered(with event: NSEvent) { super.mouseEntered(with: event) }
    override func mouseExited(with event: NSEvent) { super.mouseExited(with: event) }
    override func mouseMoved(with event: NSEvent) { super.mouseMoved(with: event) }
}

@MainActor
final class MenuBarController: NSObject, ObservableObject, NSMenuDelegate {
    private static let menuWidth: CGFloat = 380
    private static let maxMenuHeight: CGFloat = 465
    private static let minMenuHeight: CGFloat = 320
    private static let menuChromeVerticalMargin: CGFloat = 32

    private let tabState = PopoverTabState()
    var selectedTab: PopoverTab {
        get { tabState.selectedTab }
        set { tabState.selectedTab = newValue }
    }

    private let engine: TelemetryEngine
    private let settings: AppSettings
    private let openSettings: () -> Void
    private let quitApp: () -> Void

    private var statusItems: [MetricModule: NSStatusItem] = [:]
    private var fallbackItem: NSStatusItem?
    private let mainMenu = NSMenu()
    private let contentMenuItem = NSMenuItem()
    private var menuHostView: MenuHostContainerView?
    private weak var activeMenuStatusItem: NSStatusItem?
    private var cancellables = Set<AnyCancellable>()

    init(
        engine: TelemetryEngine,
        settings: AppSettings,
        openSettings: @escaping () -> Void,
        quitApp: @escaping () -> Void
    ) {
        self.engine = engine
        self.settings = settings
        self.openSettings = openSettings
        self.quitApp = quitApp
        super.init()

        setupMenu()
        observeChanges()
        syncStatusItems()
        updateAllStatusItemImages()
    }

    private func setupMenu() {
        mainMenu.autoenablesItems = false
        mainMenu.delegate = self
        mainMenu.minimumWidth = Self.menuWidth

        let rootView = PopoverContentHost(
            tabState: tabState,
            engine: engine,
            settings: settings,
            openSettings: { [weak self] in
                guard let self else { return }
                self.mainMenu.cancelTracking()
                DispatchQueue.main.async { [weak self] in
                    self?.openSettings()
                }
            },
            quitApp: { [weak self] in
                guard let self else { return }
                self.mainMenu.cancelTracking()
                DispatchQueue.main.async { [weak self] in
                    self?.quitApp()
                }
            }
        )

        let initialSize = NSSize(width: Self.menuWidth, height: Self.maxMenuHeight)
        let hostView = MenuHostContainerView(frame: NSRect(origin: .zero, size: initialSize), rootView: rootView)
        contentMenuItem.view = hostView
        contentMenuItem.isEnabled = true

        mainMenu.addItem(contentMenuItem)
        self.menuHostView = hostView

        applyAppearance()
    }

    private func computeMenuHeight(for button: NSStatusBarButton) -> CGFloat {
        let screen = button.window?.screen ?? NSScreen.main
        guard let screen else { return Self.maxMenuHeight }
        let menuBarHeight = max(NSStatusBar.system.thickness, screen.safeAreaInsets.top, 25)
        let availableHeight = floor(screen.frame.height - menuBarHeight - Self.menuChromeVerticalMargin)
        return min(Self.maxMenuHeight, max(Self.minMenuHeight, availableHeight))
    }

    private func applyAppearance() {
        let appearance: NSAppearance?
        switch settings.appearance {
        case .system: appearance = nil
        case .light: appearance = NSAppearance(named: .aqua)
        case .dark: appearance = NSAppearance(named: .darkAqua)
        }
        mainMenu.appearance = appearance
        menuHostView?.appearance = appearance
    }

    private func observeChanges() {
        // DispatchQueue.main ensures live updates continue smoothly during NSMenu eventTracking mode.
        settings.$menuBarModules
            .combineLatest(settings.$enabledModules)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _ in
                self?.syncStatusItems()
                self?.updateAllStatusItemImages()
            }
            .store(in: &cancellables)

        settings.$menuBarStyles
            .combineLatest(settings.$temperatureUnit, settings.$appearance)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _, _ in
                self?.applyAppearance()
                self?.updateAllStatusItemImages()
            }
            .store(in: &cancellables)

        engine.$snapshot
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateAllStatusItemImages()
            }
            .store(in: &cancellables)

        DistributedNotificationCenter.default().publisher(for: Notification.Name("AppleInterfaceThemeChangedNotification"))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateAllStatusItemImages()
            }
            .store(in: &cancellables)
    }

    private func syncStatusItems() {
        let desired = MetricModule.allCases.filter { settings.isShownInMenuBar($0) }
        let desiredSet = Set(desired)

        for (mod, item) in statusItems where !desiredSet.contains(mod) {
            if activeMenuStatusItem === item {
                mainMenu.cancelTracking()
                item.menu = nil
                activeMenuStatusItem = nil
            }
            NSStatusBar.system.removeStatusItem(item)
            statusItems.removeValue(forKey: mod)
        }

        for mod in desired where statusItems[mod] == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            item.autosaveName = "com.macstats.status.\(mod.rawValue)"
            if let button = item.button {
                button.imagePosition = .imageOnly
                button.target = self
                button.action = #selector(statusItemClicked(_:))
                button.sendAction(on: [.leftMouseDown, .rightMouseUp])
                button.toolTip = settings.t(mod.labelKey)
            }
            statusItems[mod] = item
        }

        if statusItems.isEmpty {
            if fallbackItem == nil {
                let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
                item.autosaveName = "com.macstats.status.fallback"
                if let button = item.button {
                    button.imagePosition = .imageOnly
                    button.target = self
                    button.action = #selector(fallbackItemClicked(_:))
                    button.sendAction(on: [.leftMouseDown, .rightMouseUp])
                    button.toolTip = "MacStats"
                }
                fallbackItem = item
            }
        } else if let fallback = fallbackItem {
            if activeMenuStatusItem === fallback {
                mainMenu.cancelTracking()
                fallback.menu = nil
                activeMenuStatusItem = nil
            }
            NSStatusBar.system.removeStatusItem(fallback)
            fallbackItem = nil
        }
    }

    private func updateAllStatusItemImages() {
        let snap = engine.snapshot
        let unit = settings.temperatureUnit

        for (mod, item) in statusItems {
            guard let button = item.button else { continue }
            let isDark = isButtonInDarkMode(button)
            button.image = StatusItemRenderer.render(
                module: mod,
                style: settings.style(for: mod),
                snapshot: snap,
                unit: unit,
                isDark: isDark
            )
            button.toolTip = "MacStats · \(settings.t(mod.labelKey))"
        }

        if let button = fallbackItem?.button {
            button.image = StatusItemRenderer.renderFallbackIcon(isDark: isButtonInDarkMode(button))
        }
    }

    private func isButtonInDarkMode(_ button: NSStatusBarButton) -> Bool {
        let match = button.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
        return match == .darkAqua
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        guard let pair = statusItems.first(where: { $0.value.button === sender }) else {
            return
        }
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu(for: pair.value, button: sender)
            return
        }
        presentMainMenu(from: pair.value, button: sender, tab: PopoverTab(module: pair.key))
    }

    @objc private func fallbackItemClicked(_ sender: NSStatusBarButton) {
        guard let fallback = fallbackItem else { return }
        if NSApp.currentEvent?.type == .rightMouseUp {
            showContextMenu(for: fallback, button: sender)
            return
        }
        presentMainMenu(from: fallback, button: sender, tab: .overview)
    }

    private func presentMainMenu(from item: NSStatusItem, button: NSStatusBarButton, tab: PopoverTab) {
        applyAppearance()
        selectedTab = tab

        let targetSize = NSSize(width: Self.menuWidth, height: computeMenuHeight(for: button))
        menuHostView?.setFrameSize(targetSize)
        menuHostView?.ensureTrackingArea()

        activeMenuStatusItem = item
        item.menu = mainMenu
        button.performClick(nil)
    }

    func menuWillOpen(_ menu: NSMenu) {
        guard menu === mainMenu else { return }
        engine.isPopupVisible = true
        menuHostView?.ensureTrackingArea()
    }

    func menuDidClose(_ menu: NSMenu) {
        guard menu === mainMenu else { return }
        engine.isPopupVisible = false
        activeMenuStatusItem?.menu = nil
        activeMenuStatusItem = nil
    }

    private func showContextMenu(for item: NSStatusItem, button: NSStatusBarButton) {
        let menu = NSMenu()
        menu.appearance = mainMenu.appearance

        let openItem = NSMenuItem(title: settings.t(.menuOpenOverview), action: #selector(menuOpenOverview(_:)), keyEquivalent: "")
        openItem.target = self
        openItem.representedObject = item
        menu.addItem(openItem)

        let langItem = NSMenuItem(title: settings.t(.menuSwitchLanguage), action: #selector(menuToggleLanguage), keyEquivalent: "")
        langItem.target = self
        menu.addItem(langItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: settings.t(.settings), action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let quitItem = NSMenuItem(title: settings.t(.quit), action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        NSMenu.popUpContextMenu(menu, with: NSApp.currentEvent ?? NSEvent(), for: button)
    }

    @objc private func menuOpenOverview(_ sender: NSMenuItem) {
        guard let item = sender.representedObject as? NSStatusItem, let button = item.button else { return }
        DispatchQueue.main.async { [weak self] in
            self?.presentMainMenu(from: item, button: button, tab: .overview)
        }
    }

    @objc private func menuToggleLanguage() {
        settings.toggleLanguageQuick()
        updateAllStatusItemImages()
    }

    @objc private func menuOpenSettings() {
        DispatchQueue.main.async { [weak self] in
            self?.openSettings()
        }
    }

    @objc private func menuQuit() {
        quitApp()
    }
}
