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
    private var preZoomFrame: NSRect?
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
        window.minSize = NSSize(width: 1100, height: 700)
        window.setFrameAutosaveName("PulseDiskMainWindowV5")
        if window.frame.width < 1100 || window.frame.height < 700 {
            var frame = window.frame
            frame.size.width = max(frame.size.width, 1140)
            frame.size.height = max(frame.size.height, 740)
            window.setFrame(frame, display: true)
        }
        syncWindowAppearance()
        runScreenshotCaptureIfRequested(window: window)
    }

    private func runScreenshotCaptureIfRequested(window: NSWindow) {
        let args = CommandLine.arguments
        guard let idx = args.firstIndex(of: "--capture-screenshots"), idx + 1 < args.count else { return }
        let outDir = URL(fileURLWithPath: args[idx + 1], isDirectory: true)
        try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

        window.setContentSize(NSSize(width: 1180, height: 760))
        window.center()

        Task { @MainActor [weak self, weak window] in
            // Wait for live telemetry & initial layout to populate
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard let self, let window, let vm = self.viewModel else { return }
            vm.selectPrimaryInternalDrive()

            @MainActor
            func capture(_ filename: String) {
                guard let contentView = window.contentView else { return }
                contentView.layoutSubtreeIfNeeded()
                let bounds = contentView.bounds
                if let rep = contentView.bitmapImageRepForCachingDisplay(in: bounds) {
                    contentView.cacheDisplay(in: bounds, to: rep)
                    if let png = rep.representation(using: .png, properties: [:]) {
                        try? png.write(to: outDir.appendingPathComponent(filename))
                    }
                }
            }

            // 1. Health tab
            vm.activeSection = .health
            try? await Task.sleep(nanoseconds: 550_000_000)
            capture("01-health.png")

            // 2. Speed Test tab — run a real quick 256 MB test so dials, Will It Work?, and How Fast? show real results!
            vm.activeSection = .speedTest
            vm.benchmarkStressSize = .quick256MB
            vm.continuousBenchmarkLoop = false
            try? await Task.sleep(nanoseconds: 300_000_000)
            vm.startSpeedBenchmark()
            for _ in 0..<60 {
                try? await Task.sleep(nanoseconds: 250_000_000)
                if !vm.isBenchmarkRunning { break }
            }
            try? await Task.sleep(nanoseconds: 650_000_000)
            capture("02-speed-test.png")

            // 3. S.M.A.R.T. tab
            vm.activeSection = .details
            try? await Task.sleep(nanoseconds: 550_000_000)
            capture("03-smart.png")

            // 4. Activity tab
            vm.activeSection = .activity
            try? await Task.sleep(nanoseconds: 550_000_000)
            capture("04-activity.png")

            // 5. Dark Mode Health preview
            let prevTheme = vm.preferences.themeMode
            vm.preferences.themeMode = .dark
            vm.activeSection = .health
            try? await Task.sleep(nanoseconds: 550_000_000)
            capture("06-dark-mode.png")
            vm.preferences.themeMode = prevTheme

            // 6. Mac Top Bar Widget + Popover Showcase (2x Retina via SwiftUI ImageRenderer)
            if #available(macOS 13.0, *) {
                let widgetShowcase = TopBarWidgetShowcaseView(viewModel: vm)
                let renderer = ImageRenderer(content: widgetShowcase)
                renderer.scale = 2.0
                if let nsImage = renderer.nsImage,
                   let tiff = nsImage.tiffRepresentation,
                   let rep = NSBitmapImageRep(data: tiff),
                   let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: outDir.appendingPathComponent("05-topbar-widget.png"))
                }
            }

            NSApp.terminate(nil)
        }
    }

    /// Expands the main window to fill `screen.visibleFrame` (between macOS top menu bar & Dock),
    /// or restores the previous window frame when double-clicked again.
    func toggleZoomMainWindow() {
        guard let win = mainWindow ?? NSApp.keyWindow,
              let screen = win.screen ?? NSScreen.main else { return }
        let target = screen.visibleFrame
        let isAlreadyFilling = abs(win.frame.width - target.width) < 12
            && abs(win.frame.height - target.height) < 12
            && abs(win.frame.origin.x - target.origin.x) < 12
            && abs(win.frame.origin.y - target.origin.y) < 12

        if isAlreadyFilling, let restore = preZoomFrame {
            preZoomFrame = nil
            win.setFrame(restore, display: true, animate: true)
        } else {
            preZoomFrame = win.frame
            win.setFrame(target, display: true, animate: true)
        }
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
            let hosting = NSHostingController(
                rootView: TopBarPopoverWidgetView(viewModel: vm) { [weak self] in
                    self?.statusPopover?.performClose(nil)
                }
            )
            if #available(macOS 13.0, *) {
                hosting.sizingOptions = .preferredContentSize
            }
            pop.contentSize = NSSize(width: 316, height: 460)
            pop.contentViewController = hosting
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
                .frame(minWidth: 1100, idealWidth: 1180, minHeight: 700, idealHeight: 760)
                .background(
                    StudioWindowObserver { win in
                        let delegate = appDelegate
                        delegate.viewModel = viewModel
                        viewModel.onToggleZoomRequested = { [weak delegate] in
                            delegate?.toggleZoomMainWindow()
                        }
                        delegate.attachMainWindow(win)
                    }
                )
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("About PulseDisk & Mac Compatibility…") {
                    viewModel.openSettings(tab: .aboutAndMacCheck)
                }
                Button("Check for Updates…") {
                    viewModel.checkForUpdates(userInitiated: true)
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
