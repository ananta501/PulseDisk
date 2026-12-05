import AppKit
import PulseDiskCore
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class PulseDiskViewModel: ObservableObject {
    @Published var preferences: AppPreferences {
        didSet {
            preferences.save()
            reevaluateAllSnapshots()
            onMenuBarNeedsRefresh?()
            onAppearanceChanged?()
        }
    }

    @Published var systemIsDark: Bool = true
    @Published var focusMode: WorkspaceFocusMode = .monitor {
        didSet {
            if focusMode == .simulator {
                activeSection = .trajectory
                preferences.useScenarioWriteOverride = true
            } else {
                preferences.useScenarioWriteOverride = false
            }
        }
    }
    @Published var activeSection: DashboardSection = .overview

    @Published private(set) var drives: [DriveSnapshot] = []
    @Published var selectedDriveID: String = "" {
        didSet {
            syncDefaultSelectedIndicator()
            onMenuBarNeedsRefresh?()
        }
    }
    @Published var selectedIndicatorID: String? = nil

    @Published private(set) var topWriters: [ProcessWriteSummary] = []
    @Published private(set) var runtime: SystemRuntimeSummary? = nil
    @Published private(set) var historySnapshots: [DriveSnapshot] = []

    @Published var isRefreshing: Bool = false
    @Published var statusToast: String? = nil
    @Published var isShowingSettingsSheet: Bool = false
    @Published var isShowingSmartctlSheet: Bool = false
    @Published var pastedSmartctlText: String = ""

    var onPresentMainWindowRequested: (() -> Void)?
    var onAppearanceChanged: (() -> Void)?
    var onMenuBarNeedsRefresh: (() -> Void)?

    private let historyStore = SnapshotHistoryStore()
    private var refreshTimer: Timer?
    private var importedSnapshots: [DriveSnapshot] = []

    init() {
        self.preferences = AppPreferences.load()
        refreshSystemAppearance()
        self.historySnapshots = historyStore.loadSnapshots()
        refreshTelemetry(recordToHistory: true)
        startBackgroundRefreshTimer()
    }

    // MARK: - Computed Properties

    var effectiveIsDark: Bool {
        switch preferences.themeMode {
        case .auto: return systemIsDark
        case .light: return false
        case .dark: return true
        }
    }

    var effectiveColorScheme: ColorScheme {
        effectiveIsDark ? .dark : .light
    }

    var liveHardwareDrives: [DriveSnapshot] {
        drives.filter { !$0.isReferenceProfile }
    }

    var referenceBenchmarkDrives: [DriveSnapshot] {
        drives.filter { $0.isReferenceProfile }
    }

    var selectedDrive: DriveSnapshot? {
        drives.first(where: { $0.diskIdentity == selectedDriveID }) ?? drives.first
    }

    var selectedIndicator: SMARTIndicator? {
        guard let drive = selectedDrive else { return nil }
        if let id = selectedIndicatorID, let match = drive.indicators.first(where: { $0.id == id }) {
            return match
        }
        return drive.indicators.first
    }

    var historyForSelectedDrive: [DriveSnapshot] {
        guard let drive = selectedDrive else { return [] }
        let saved = historySnapshots.filter { $0.diskIdentity == drive.diskIdentity }
        return saved.isEmpty ? [drive] : saved
    }

    var currentProjection: LifespanProjection {
        guard let drive = selectedDrive else {
            let dummy = MacSystemTelemetryCollector.makeVideoReferenceProfiles()[0]
            return LifespanProjector.project(snapshot: dummy)
        }
        return LifespanProjector.project(
            snapshot: drive,
            historyForDisk: historyForSelectedDrive,
            runtime: runtime,
            userOwnedDaysOverride: preferences.useCustomOwnedDays ? preferences.customOwnedDays : nil,
            customDailyWriteGBOverride: preferences.useScenarioWriteOverride ? preferences.scenarioWriteGBPerDay : nil
        )
    }

    var menuBarSummaryText: String {
        guard let drive = liveHardwareDrives.first ?? selectedDrive else {
            return ""
        }
        switch preferences.menuBarMetric {
        case .healthPercent:
            return "\(drive.overallHealthRating)%"
        case .lifetimeLeft:
            if let left = drive.ssdLifetimeLeftPercent {
                return "\(left)%"
            }
            return "\(drive.overallHealthRating)%"
        case .dailyWriteRate:
            let proj = LifespanProjector.project(
                snapshot: drive,
                historyForDisk: historySnapshots.filter { $0.diskIdentity == drive.diskIdentity },
                runtime: runtime
            )
            let gb = proj.effectiveBytesPerDay / 1_000_000_000.0
            return String(format: "%.0fG/d", gb)
        case .temperature:
            if let temp = drive.temperatureCelsius {
                return "\(temp)°C"
            }
            return "\(drive.overallHealthRating)%"
        case .iconOnly:
            return ""
        }
    }

    // MARK: - Actions (100% Strictly Read-Only)

    func refreshSystemAppearance() {
        let match = NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
        systemIsDark = (match == .darkAqua)
    }

    func refreshTelemetry(recordToHistory: Bool = false, showToast: Bool = false) {
        isRefreshing = true
        let prevMap = historyStore.latestSnapshotsByIdentity()
        let includeRefs = preferences.showVideoReferenceProfiles
        let freeWarn = preferences.freeSpaceWarningPercent
        let tempWarn = preferences.tempWarningCelsius

        let bundle = MacSystemTelemetryCollector.collectAllReadOnly(
            previousSnapshotsByIdentity: prevMap,
            includeReferenceProfiles: includeRefs
        )

        var combined = bundle.drives
        for idx in combined.indices {
            DriveHealthEvaluator.evaluate(
                snapshot: &combined[idx],
                previousSnapshot: prevMap[combined[idx].diskIdentity],
                runtime: bundle.runtime,
                freeSpaceWarningPercent: freeWarn,
                tempWarningCelsius: tempWarn
            )
        }
        combined.append(contentsOf: importedSnapshots)

        self.runtime = bundle.runtime
        self.topWriters = bundle.topWriters
        self.drives = combined

        if !combined.contains(where: { $0.diskIdentity == selectedDriveID }),
           let first = combined.first {
            selectedDriveID = first.diskIdentity
        }
        syncDefaultSelectedIndicator()

        if recordToHistory {
            self.historySnapshots = historyStore.recordSnapshots(combined, forceAppend: false)
        }

        isRefreshing = false
        onMenuBarNeedsRefresh?()

        if showToast {
            presentToast("Read-only S.M.A.R.T. & process telemetry refreshed")
        }
    }

    func logManualSnapshot() {
        self.historySnapshots = historyStore.recordSnapshots(drives, forceAppend: true)
        presentToast("Saved local S.M.A.R.T. snapshot (\(historyForSelectedDrive.count) recorded)")
    }

    func decodePastedSmartctlReport() {
        guard let snap = MacSystemTelemetryCollector.snapshotFromPastedSmartctl(
            pastedSmartctlText,
            runtime: runtime
        ) else {
            presentToast("Could not parse smartctl output — paste full `smartctl -a` text or JSON")
            return
        }
        importedSnapshots.removeAll { $0.diskIdentity == snap.diskIdentity }
        importedSnapshots.insert(snap, at: 0)
        isShowingSmartctlSheet = false
        pastedSmartctlText = ""
        refreshTelemetry(recordToHistory: false)
        selectedDriveID = snap.diskIdentity
        activeSection = .overview
        presentToast("Decoded \(snap.model) S.M.A.R.T. report")
    }

    func loadSampleSmartctlIntoSheet() {
        pastedSmartctlText = """
        Model Number: APPLE SSD AP0512Z
        Serial Number: C02SAMPLE8842
        Firmware Version: 873.100.4
        SMART overall-health self-assessment test result: PASSED
        Critical Warning: 0x00
        Temperature: 36 Celsius
        Available Spare: 100%
        Available Spare Threshold: 99%
        Percentage Used: 4%
        Data Units Read: 148,200,000 [75.8 TB]
        Data Units Written: 88,450,000 [45.2 TB]
        Host Read Commands: 1,920,400,100
        Host Write Commands: 1,310,200,450
        Power Cycles: 164
        Power On Hours: 2,190
        Unsafe Shutdowns: 3
        Media and Data Integrity Errors: 0
        Error Information Log Entries: 0
        """
    }

    func copyBrewInstallSmartmontools() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString("brew install smartmontools", forType: .string)
        presentToast("Copied `brew install smartmontools` to clipboard")
    }

    func copyHealthCardPNGToClipboard() {
        guard let drive = selectedDrive,
              let pngData = HealthCardRenderer.renderCardPNGData(
                  snapshot: drive,
                  projection: currentProjection,
                  runtime: runtime,
                  hideSerial: preferences.hideSerialNumbers,
                  isDark: effectiveIsDark
              ),
              let image = NSImage(data: pngData) else {
            presentToast("Unable to render health card")
            return
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([image])
        presentToast("Copied 2x Retina SSD Health Card (serial redacted) to clipboard")
    }

    func saveHealthCardPNGToDisk() {
        guard let drive = selectedDrive,
              let pngData = HealthCardRenderer.renderCardPNGData(
                  snapshot: drive,
                  projection: currentProjection,
                  runtime: runtime,
                  hideSerial: preferences.hideSerialNumbers,
                  isDark: effectiveIsDark
              ) else {
            return
        }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.canCreateDirectories = true
        let safeModel = drive.bsdName.replacingOccurrences(of: "/", with: "-")
        panel.nameFieldStringValue = "PulseDisk-\(safeModel)-HealthCard.png"

        if panel.runModal() == .OK, let url = panel.url {
            try? pngData.write(to: url, options: .atomic)
            presentToast("Saved \(url.lastPathComponent)")
        }
    }

    func makeDragCardItemProvider() -> NSItemProvider {
        guard let drive = selectedDrive,
              let pngData = HealthCardRenderer.renderCardPNGData(
                  snapshot: drive,
                  projection: currentProjection,
                  runtime: runtime,
                  hideSerial: preferences.hideSerialNumbers,
                  isDark: effectiveIsDark
              ) else {
            return NSItemProvider()
        }
        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("PulseDisk-\(drive.bsdName)-Health.png")
        try? pngData.write(to: tmpURL, options: .atomic)
        if let provider = NSItemProvider(contentsOf: tmpURL) {
            provider.suggestedName = tmpURL.lastPathComponent
            return provider
        }
        return NSItemProvider()
    }

    func copyMarkdownReportToClipboard() {
        guard let drive = selectedDrive else { return }
        let md = DiagnosticReportFormatter.makeMarkdownReport(
            snapshot: drive,
            projection: currentProjection,
            runtime: runtime,
            topWriters: topWriters,
            redactSerial: preferences.hideSerialNumbers
        )
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(md, forType: .string)
        presentToast("Copied full Markdown S.M.A.R.T. & Trajectory report")
    }

    func exportDiagnosticReportToDisk() {
        guard let drive = selectedDrive else { return }
        let md = DiagnosticReportFormatter.makeMarkdownReport(
            snapshot: drive,
            projection: currentProjection,
            runtime: runtime,
            topWriters: topWriters,
            redactSerial: preferences.hideSerialNumbers
        )
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.plainText]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "PulseDisk-\(drive.bsdName)-Report.md"

        if panel.runModal() == .OK, let url = panel.url {
            try? md.data(using: .utf8)?.write(to: url, options: .atomic)
            presentToast("Exported \(url.lastPathComponent)")
        }
    }

    func resetTrajectoryCalibration() {
        preferences.useCustomOwnedDays = false
        preferences.customOwnedDays = 365.0
        preferences.useScenarioWriteOverride = false
        preferences.scenarioWriteGBPerDay = 50.0
        focusMode = .monitor
        presentToast("Reset trajectory calibration to live hardware telemetry")
    }

    // MARK: - Private Helpers

    private func reevaluateAllSnapshots() {
        let prevMap = historyStore.latestSnapshotsByIdentity()
        let currentLive = drives.filter { !$0.isReferenceProfile && $0.source != .smartctlPasted }
        var updated: [DriveSnapshot] = []
        for var snap in currentLive {
            DriveHealthEvaluator.evaluate(
                snapshot: &snap,
                previousSnapshot: prevMap[snap.diskIdentity],
                runtime: runtime,
                freeSpaceWarningPercent: preferences.freeSpaceWarningPercent,
                tempWarningCelsius: preferences.tempWarningCelsius
            )
            updated.append(snap)
        }
        updated.append(contentsOf: importedSnapshots)
        if preferences.showVideoReferenceProfiles {
            updated.append(contentsOf: MacSystemTelemetryCollector.makeVideoReferenceProfiles(runtime: runtime))
        }
        self.drives = updated
        if !updated.contains(where: { $0.diskIdentity == selectedDriveID }), let first = updated.first {
            selectedDriveID = first.diskIdentity
        }
    }

    private func syncDefaultSelectedIndicator() {
        guard let drive = selectedDrive else {
            selectedIndicatorID = nil
            return
        }
        if let cur = selectedIndicatorID, drive.indicators.contains(where: { $0.id == cur }) {
            return
        }
        selectedIndicatorID = drive.indicators.first(where: { $0.id == "percentage_used" })?.id
            ?? drive.indicators.first?.id
    }

    private func startBackgroundRefreshTimer() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshTelemetry(recordToHistory: true)
            }
        }
    }

    func presentToast(_ message: String) {
        withAnimation(.easeInOut(duration: 0.18)) {
            statusToast = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { [weak self] in
            if self?.statusToast == message {
                withAnimation(.easeInOut(duration: 0.2)) {
                    self?.statusToast = nil
                }
            }
        }
    }
}
