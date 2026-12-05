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
                self?.syncWindowAndMenuAppearance()
            }
            viewModel?.onMenuBarNeedsRefresh = { [weak self] in
                self?.refreshMenuBarTitle()
            }
            syncWindowAndMenuAppearance()
            refreshMenuBarTitle()
        }
    }

    private weak var mainWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private var statusSummaryMenuItem: NSMenuItem?
    private var themeMenuItems: [AppThemeMode: NSMenuItem] = [:]

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        setupMenuBarStatusItem()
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

    /// Keep PulseDisk alive in the macOS Menu Bar when closing window with `⌘W` (`⌘Q` quits cleanly).
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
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
        window.minSize = NSSize(width: 1264, height: 680)
        window.setFrameAutosaveName("PulseDiskMainWindow")
        syncWindowAndMenuAppearance()
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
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

    private func setupMenuBarStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "internaldrive.fill", accessibilityDescription: "PulseDisk SSD Health")
            button.imagePosition = .imageLeading
            button.font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        }

        let menu = NSMenu()

        let summaryItem = NSMenuItem(title: "SSD Status: Checking…", action: nil, keyEquivalent: "")
        summaryItem.isEnabled = false
        menu.addItem(summaryItem)
        self.statusSummaryMenuItem = summaryItem

        menu.addItem(.separator())

        let openItem = NSMenuItem(title: "Open PulseDisk Studio", action: #selector(menuOpenMainWindow), keyEquivalent: "0")
        openItem.target = self
        menu.addItem(openItem)

        let refreshItem = NSMenuItem(title: "Refresh S.M.A.R.T. Telemetry", action: #selector(menuRefreshTelemetry), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let snapItem = NSMenuItem(title: "Log Wear Snapshot", action: #selector(menuLogSnapshot), keyEquivalent: "s")
        snapItem.target = self
        menu.addItem(snapItem)

        let copyCardItem = NSMenuItem(title: "Copy 2x Health Card PNG", action: #selector(menuCopyCard), keyEquivalent: "c")
        copyCardItem.target = self
        menu.addItem(copyCardItem)

        menu.addItem(.separator())

        let appearanceMenu = NSMenu()
        for mode in AppThemeMode.allCases {
            let mItem = NSMenuItem(title: mode.menuTitle, action: #selector(menuSelectTheme(_:)), keyEquivalent: "")
            mItem.target = self
            mItem.representedObject = mode.rawValue
            appearanceMenu.addItem(mItem)
            themeMenuItems[mode] = mItem
        }
        let appearanceParent = NSMenuItem(title: "Appearance", action: nil, keyEquivalent: "")
        appearanceParent.submenu = appearanceMenu
        menu.addItem(appearanceParent)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit PulseDisk", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        menu.addItem(quitItem)

        item.menu = menu
        self.statusItem = item
        refreshMenuBarTitle()
    }

    func refreshMenuBarTitle() {
        guard let vm = viewModel else { return }
        if let button = statusItem?.button {
            let text = vm.menuBarSummaryText
            button.title = text.isEmpty ? "" : " \(text)"
        }
        if let primary = vm.liveHardwareDrives.first ?? vm.selectedDrive {
            let proj = LifespanProjector.project(snapshot: primary, runtime: vm.runtime)
            statusSummaryMenuItem?.title = "\(primary.model): \(primary.overallHealthTier.displayTitle) · \(StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay))"
        }
    }

    private func syncWindowAndMenuAppearance() {
        guard let vm = viewModel else { return }
        let targetAppearance: NSAppearance? = {
            switch vm.preferences.themeMode {
            case .auto: return nil
            case .light: return NSAppearance(named: .aqua)
            case .dark: return NSAppearance(named: .darkAqua)
            }
        }()
        mainWindow?.appearance = targetAppearance
        for (mode, item) in themeMenuItems {
            item.state = (vm.preferences.themeMode == mode) ? .on : .off
        }
    }

    @objc private func menuOpenMainWindow() { _ = showMainWindow() }
    @objc private func menuRefreshTelemetry() { viewModel?.refreshTelemetry(recordToHistory: false, showToast: true) }
    @objc private func menuLogSnapshot() { viewModel?.logManualSnapshot() }
    @objc private func menuCopyCard() { viewModel?.copyHealthCardPNGToClipboard() }
    @objc private func menuSelectTheme(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String, let mode = AppThemeMode(rawValue: raw) {
            viewModel?.preferences.themeMode = mode
        }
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
            CommandGroup(replacing: .appSettings) {
                Button("Settings & Read-Only Safety…") {
                    viewModel.isShowingSettingsSheet = true
                }
                .keyboardShortcut(",", modifiers: [.command])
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
