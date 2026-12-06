import AppKit
import PulseDiskCore
import SwiftUI

struct StudioWindowObserver: NSViewRepresentable {
    let onWindowAttached: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { [weak view] in
            if let win = view?.window {
                onWindowAttached(win)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { [weak nsView] in
            if let win = nsView?.window {
                onWindowAttached(win)
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    weak var viewModel: PulseDiskViewModel? {
        didSet {
            viewModel?.onPresentMainWindowRequested = { [weak self] in
                _ = self?.showMainWindow()
            }
            viewModel?.onAppearanceChanged = { [weak self] in
                self?.syncWindowAppearance()
            }
            viewModel?.onMenuBarNeedsRefresh = { [weak self] in
                self?.syncTopBarWidgetVisibilityAndContent()
            }
            syncWindowAppearance()
            syncTopBarWidgetVisibilityAndContent()
        }
    }

    private weak var mainWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private var statusPopover: NSPopover?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        syncTopBarWidgetVisibilityAndContent()
    }

    func applicationWillTerminate(_ notification: Notification) {
        viewModel?.stopSpeedBenchmark()
        DiskSpeedBenchmarkService.cleanupStaleBenchmarkFiles()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        viewModel?.refreshSystemAppearance()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if showMainWindow() {
            return false
        }
        return !flag
    }

    /// When Top Bar Widget is DISABLED (default), closing the window exits cleanly with zero background footprint.
    /// When Top Bar Widget is ENABLED by the user, closing the window keeps the Top Bar Widget running!
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !(viewModel?.preferences.enableTopBarWidget ?? false)
    }

    func attachMainWindow(_ window: NSWindow) {
        if let existing = mainWindow, existing !== window {
            window.delegate = nil
            window.orderOut(nil)
            window.close()
            _ = showMainWindow()
            return
        }
        guard mainWindow !== window else { return }
        mainWindow = window
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .disallowed
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isOpaque = false
        window.backgroundColor = .clear
        window.minSize = NSSize(width: 1120, height: 680)
        window.setFrameAutosaveName("PulseDiskMainWindowV4")
        syncWindowAppearance()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if viewModel?.preferences.enableTopBarWidget == true {
            sender.orderOut(nil)
            return false
        }
        return true
    }

    @discardableResult
    func showMainWindow() -> Bool {
        guard let win = mainWindow ?? NSApp.windows.first(where: { $0.styleMask.contains(.titled) && !($0 is NSPanel) }) else {
            return false
        }
        if win.isMiniaturized {
            win.deminiaturize(nil)
        }
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        return true
    }

    // MARK: - Opt-In Stats-Style Mac Top Bar Widget & Popover (Disabled by Default)

    func syncTopBarWidgetVisibilityAndContent() {
        guard let vm = viewModel else { return }

        guard vm.preferences.enableTopBarWidget else {
            if let popover = statusPopover, popover.isShown {
                popover.performClose(nil)
            }
            if let item = statusItem {
                NSStatusBar.system.removeStatusItem(item)
                statusItem = nil
            }
            return
        }

        if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
            if let button = item.button {
                button.target = self
                button.action = #selector(handleStatusBarClick(_:))
                button.sendAction(on: [.leftMouseUp, .rightMouseUp])
                button.imagePosition = .imageOnly
            }
            self.statusItem = item
        }

        if statusPopover == nil {
            let pop = NSPopover()
            pop.behavior = .transient
            pop.animates = true
            pop.contentSize = NSSize(width: 308, height: 420)
            pop.contentViewController = NSHostingController(
                rootView: TopBarPopoverWidgetView(viewModel: vm) { [weak self] in
                    self?.statusPopover?.performClose(nil)
                }
            )
            self.statusPopover = pop
            syncWindowAppearance()
        }

        let primary = vm.primaryHardwareDrive
        let proj = vm.primaryHardwareProjection
        let cols = TopBarStatusRenderer.columns(
            style: vm.preferences.menuBarMetric,
            drive: primary,
            projection: proj
        )

        if let button = statusItem?.button {
            button.title = ""
            button.image = TopBarStatusRenderer.renderTemplateStatusImage(columns: cols)
            button.toolTip = primary.map { "\($0.model) — \($0.overallHealthTier.displayTitle) (Click for live telemetry)" } ?? "PulseDisk"
        }
    }

    @objc private func handleStatusBarClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover(relativeTo: sender)
            return
        }
        if event.type == .rightMouseUp {
            presentQuickContextMenu(from: sender)
        } else {
            togglePopover(relativeTo: sender)
        }
    }

    private func togglePopover(relativeTo button: NSStatusBarButton) {
        guard let pop = statusPopover else { return }
        if pop.isShown {
            pop.performClose(button)
        } else {
            viewModel?.refreshSystemAppearance()
            syncWindowAppearance()
            pop.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            pop.contentViewController?.view.window?.makeKey()
        }
    }

    private func presentQuickContextMenu(from button: NSStatusBarButton) {
        let menu = NSMenu()
        let openItem = NSMenuItem(title: "Open PulseDisk Studio", action: #selector(menuOpenMainWindow), keyEquivalent: "")
        openItem.target = self
        menu.addItem(openItem)

        let settingsItem = NSMenuItem(title: "Top Bar Widget Settings…", action: #selector(menuOpenWidgetSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let hideItem = NSMenuItem(title: "Disable Top Bar Widget", action: #selector(menuDisableWidget), keyEquivalent: "")
        hideItem.target = self
        menu.addItem(hideItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit PulseDisk", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        statusItem?.menu = menu
        button.performClick(nil)
        statusItem?.menu = nil
    }

    @objc private func menuOpenMainWindow() { _ = showMainWindow() }
    @objc private func menuOpenWidgetSettings() {
        _ = showMainWindow()
        viewModel?.openSettings(tab: .generalAndWidget)
    }
    @objc private func menuDisableWidget() {
        viewModel?.preferences.enableTopBarWidget = false
        _ = showMainWindow()
    }

    private func syncWindowAppearance() {
        guard let vm = viewModel else { return }
        let targetAppearance: NSAppearance? = {
            switch vm.preferences.themeMode {
            case .auto: return nil
            case .light: return NSAppearance(named: .aqua)
            case .dark: return NSAppearance(named: .darkAqua)
            }
        }()
        mainWindow?.appearance = targetAppearance
        statusPopover?.appearance = targetAppearance
    }
}

@main
struct PulseDiskApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var viewModel = PulseDiskViewModel()

    var body: some Scene {
        WindowGroup("PulseDisk") {
            PulseDiskMainView(viewModel: viewModel)
                .background(
                    StudioWindowObserver { win in
                        appDelegate.viewModel = viewModel
                        appDelegate.attachMainWindow(win)
                    }
                )
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About PulseDisk & Mac Compatibility…") {
                    viewModel.openSettings(tab: .aboutAndMacCheck)
                }
            }

            CommandGroup(replacing: .appSettings) {
                Button("Settings & Top Bar Widget…") {
                    viewModel.openSettings(tab: .generalAndWidget)
                }
                .keyboardShortcut(",", modifiers: [.command])

                Button("First-Launch & Force-Install Safety Guide…") {
                    viewModel.openSettings(tab: .forceInstallGuide)
                }
            }

            CommandMenu("Diagnostics") {
                Button("Refresh Read-Only Telemetry") {
                    viewModel.refreshTelemetry(recordToHistory: false, showToast: true)
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("Log S.M.A.R.T. Wear Snapshot") {
                    viewModel.logManualSnapshot()
                }
                .keyboardShortcut("s", modifiers: [.command])

                Button("Decode Pasted smartctl Output…") {
                    viewModel.isShowingSmartctlSheet = true
                }
                .keyboardShortcut("i", modifiers: [.command])

                Divider()

                Toggle("Show Mac Top Bar Widget", isOn: $viewModel.preferences.enableTopBarWidget)

                Divider()

                Button("Copy 2x Health Card PNG") {
                    viewModel.copyHealthCardPNGToClipboard()
                }
                .keyboardShortcut("c", modifiers: [.command])

                Button("Save 2x Health Card PNG…") {
                    viewModel.saveHealthCardPNGToDisk()
                }
                .keyboardShortcut("s", modifiers: [.command, .shift])

                Button("Copy Markdown Diagnostic Report") {
                    viewModel.copyMarkdownReportToClipboard()
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])

                Button("Export Diagnostic Report (.md)…") {
                    viewModel.exportDiagnosticReportToDisk()
                }
                .keyboardShortcut("e", modifiers: [.command])
            }

            CommandMenu("View") {
                ForEach(DashboardSection.allCases) { sec in
                    Button(sec.rawValue) {
                        viewModel.activeSection = sec
                    }
                    .keyboardShortcut(KeyEquivalent(Character(sec.shortcutDigit)), modifiers: [.command])
                }
            }
        }
    }
}
