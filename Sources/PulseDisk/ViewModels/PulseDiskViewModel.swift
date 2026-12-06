import AppKit
import PulseDiskCore
import SwiftUI
import UniformTypeIdentifiers

private final class AtomicCancelBox: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }
}

@MainActor
final class PulseDiskViewModel: ObservableObject {
    @Published var preferences: AppPreferences {
        didSet {
            preferences.save()
            if oldValue.freeSpaceWarningPercent != preferences.freeSpaceWarningPercent
                || oldValue.tempWarningCelsius != preferences.tempWarningCelsius {
                reevaluateAllSnapshots()
            }
            if oldValue.enableTopBarWidget != preferences.enableTopBarWidget
                || oldValue.menuBarMetric != preferences.menuBarMetric {
                onMenuBarNeedsRefresh?()
            }
            if oldValue.themeMode != preferences.themeMode {
                onAppearanceChanged?()
            }
        }
    }

    @Published var systemIsDark: Bool = true
    @Published var activeSection: DashboardSection = .health

    @Published private(set) var drives: [DriveSnapshot] = []
    @Published var selectedDriveID: String = ""
    @Published var expandedIndicatorID: String? = "percentage_used"

    @Published private(set) var topWriters: [ProcessWriteSummary] = []
    @Published private(set) var runtime: SystemRuntimeSummary? = nil
    @Published private(set) var historySnapshots: [DriveSnapshot] = []

    // Blackmagic-style Speed Benchmark State (Strictly User-Initiated)
    @Published var benchmarkStressSize: BenchmarkStressSize = .standard1GB
    @Published var benchmarkTargetURL: URL? = nil
    @Published var benchmarkPhase: BenchmarkPhase = .idle
    @Published var benchmarkProgress: Double = 0.0
    @Published var liveWriteMBps: Double = 0.0
    @Published var liveReadMBps: Double = 0.0
    @Published var liveRandom4KWriteMBps: Double = 0.0
    @Published var liveRandom4KReadMBps: Double = 0.0
    @Published var benchmarkErrorMessage: String? = nil
    @Published private(set) var lastBenchmarkResult: DiskSpeedBenchmarkResult? = nil
    @Published private(set) var benchmarkHistory: [DiskSpeedBenchmarkResult] = []

    @Published var isRefreshing: Bool = false
    @Published var statusToast: String? = nil
    @Published var isShowingSettingsSheet: Bool = false
    @Published var activeSettingsTab: SettingsSheetTab = .generalAndWidget
    @Published var isShowingSmartctlSheet: Bool = false
    @Published var pastedSmartctlText: String = ""
    @Published var showCalibrationControls: Bool = false

    var onPresentMainWindowRequested: (() -> Void)?
    var onAppearanceChanged: (() -> Void)?
    var onMenuBarNeedsRefresh: (() -> Void)?

    private let historyStore = SnapshotHistoryStore()
    private var refreshTimer: Timer?
    private var importedSnapshots: [DriveSnapshot] = []
    private var activeCancelBox: AtomicCancelBox? = nil

    init() {
        self.preferences = AppPreferences.load()
        DiskSpeedBenchmarkService.cleanupStaleBenchmarkFiles()
        refreshSystemAppearance()
        self.historySnapshots = historyStore.loadSnapshots()
        refreshTelemetry(recordToHistory: true)
        startBackgroundRefreshTimer()
        observeVolumeMountEvents()
    }

    private func observeVolumeMountEvents() {
        let nc = NSWorkspace.shared.notificationCenter
        let handler: @Sendable (Notification) -> Void = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshTelemetry(recordToHistory: false, showToast: false)
            }
        }
        nc.addObserver(forName: NSWorkspace.didMountNotification, object: nil, queue: .main, using: handler)
        nc.addObserver(forName: NSWorkspace.didUnmountNotification, object: nil, queue: .main, using: handler)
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

    /// Always pinned to the primary physical Mac SSD (never shifted by tab switches or What-If sliders).
    var primaryHardwareDrive: DriveSnapshot? {
        liveHardwareDrives.first ?? drives.first
    }

    var primaryHardwareProjection: LifespanProjection? {
        guard let primary = primaryHardwareDrive else { return nil }
        let hist = historySnapshots.filter { $0.diskIdentity == primary.diskIdentity }
        return LifespanProjector.project(
            snapshot: primary,
            historyForDisk: hist,
            runtime: runtime
        )
    }

    var selectedDrive: DriveSnapshot? {
        drives.first(where: { $0.diskIdentity == selectedDriveID }) ?? drives.first
    }

    var historyForSelectedDrive: [DriveSnapshot] {
        guard let drive = selectedDrive else { return [] }
        let saved = historySnapshots.filter { $0.diskIdentity == drive.diskIdentity }
        return saved.isEmpty ? [drive] : saved
    }

    var currentProjection: LifespanProjection {
        guard let drive = selectedDrive else {
            let fallback = DriveSnapshot(
                diskIdentity: "fallback",
                bsdName: "disk0",
                volumeName: "Macintosh HD",
                model: "Apple Internal SSD",
                serialNumber: "",
                firmware: "",
                interconnect: "Apple Fabric",
                protocolKind: .nvme,
                isInternal: true,
                source: .macOSFallback,
                completeness: .basicOSOnly,
                totalCapacityBytes: 512_000_000_000,
                availableCapacityBytes: 256_000_000_000
            )
            return LifespanProjector.project(snapshot: fallback, runtime: runtime)
        }
        return LifespanProjector.project(
            snapshot: drive,
            historyForDisk: historyForSelectedDrive,
            runtime: runtime,
            userOwnedDaysOverride: preferences.useCustomOwnedDays ? preferences.customOwnedDays : nil,
            customDailyWriteGBOverride: preferences.useScenarioWriteOverride ? preferences.scenarioWriteGBPerDay : nil
        )
    }

    var isBenchmarkRunning: Bool {
        switch benchmarkPhase {
        case .writingSequential, .readingSequential, .random4K, .cleaningUp:
            return true
        default:
            return false
        }
    }

    var benchmarkTargetDisplayName: String {
        if let url = benchmarkTargetURL {
            return url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent
        }
        return selectedDrive?.volumeName ?? "Macintosh HD (App Cache)"
    }

    // MARK: - Telemetry & Snapshot Actions (100% Read-Only)

    func openSettings(tab: SettingsSheetTab = .generalAndWidget) {
        activeSettingsTab = tab
        isShowingSettingsSheet = true
    }

    func refreshSystemAppearance() {
        let match = NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua])
        systemIsDark = (match == .darkAqua)
    }

    func refreshTelemetry(recordToHistory: Bool = false, showToast: Bool = false) {
        isRefreshing = true
        let prevMap = historyStore.latestSnapshotsByIdentity()
        let freeWarn = preferences.freeSpaceWarningPercent
        let tempWarn = preferences.tempWarningCelsius

        let bundle = MacSystemTelemetryCollector.collectAllReadOnly(
            previousSnapshotsByIdentity: prevMap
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

        if recordToHistory {
            self.historySnapshots = historyStore.recordSnapshots(combined, forceAppend: false)
        }

        isRefreshing = false
        onMenuBarNeedsRefresh?()

        if showToast {
            presentToast("S.M.A.R.T. & system telemetry refreshed")
        }
    }

    func logManualSnapshot() {
        self.historySnapshots = historyStore.recordSnapshots(drives, forceAppend: true)
        presentToast("Saved local S.M.A.R.T. snapshot (\(historyForSelectedDrive.count) recorded)")
    }

    // MARK: - User-Initiated Blackmagic-Style Speed Benchmark

    func chooseBenchmarkFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Select Target Folder"
        panel.message = "Choose a writable folder on the internal or external SSD you want to benchmark."
        if panel.runModal() == .OK, let url = panel.url {
            benchmarkTargetURL = url
            presentToast("Benchmark target set to \(url.lastPathComponent)")
        }
    }

    func startSpeedBenchmark() {
        guard !isBenchmarkRunning else { return }
        benchmarkErrorMessage = nil
        benchmarkPhase = .writingSequential
        benchmarkProgress = 0.02
        liveWriteMBps = 0
        liveReadMBps = 0
        liveRandom4KWriteMBps = 0
        liveRandom4KReadMBps = 0

        let cancelBox = AtomicCancelBox()
        activeCancelBox = cancelBox

        let targetURL = benchmarkTargetURL
        let volName = benchmarkTargetDisplayName
        let stress = benchmarkStressSize
        let startTemp = selectedDrive?.temperatureCelsius

        Task.detached(priority: .userInitiated) { [weak self] in
            do {
                let result = try DiskSpeedBenchmarkService.runBenchmark(
                    targetDirectory: targetURL,
                    targetVolumeName: volName,
                    stressSize: stress,
                    startTempCelsius: startTemp,
                    readCurrentTemp: {
                        MacSystemTelemetryCollector.collectAllReadOnly().drives.first?.temperatureCelsius
                    },
                    shouldCancel: { cancelBox.isCancelled },
                    onProgress: { update in
                        Task { @MainActor [weak self] in
                            guard let self else { return }
                            self.benchmarkPhase = update.phase
                            self.benchmarkProgress = update.progress
                            self.liveWriteMBps = update.liveWriteMBps
                            self.liveReadMBps = update.liveReadMBps
                            self.liveRandom4KWriteMBps = update.liveRandom4KWriteMBps
                            self.liveRandom4KReadMBps = update.liveRandom4KReadMBps
                        }
                    }
                )
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    self.activeCancelBox = nil
                    self.benchmarkPhase = .completed
                    self.benchmarkProgress = 1.0
                    self.liveWriteMBps = result.sequentialWriteMBps
                    self.liveReadMBps = result.sequentialReadMBps
                    self.liveRandom4KWriteMBps = result.random4KWriteMBps
                    self.liveRandom4KReadMBps = result.random4KReadMBps
                    self.lastBenchmarkResult = result
                    self.benchmarkHistory.insert(result, at: 0)
                    if self.benchmarkHistory.count > 12 {
                        self.benchmarkHistory = Array(self.benchmarkHistory.prefix(12))
                    }
                    self.presentToast(String(format: "Benchmark complete: %.0f MB/s Write · %.0f MB/s Read", result.sequentialWriteMBps, result.sequentialReadMBps))
                    self.onMenuBarNeedsRefresh?()
                }
            } catch DiskBenchmarkError.cancelled {
                await MainActor.run { [weak self] in
                    self?.activeCancelBox = nil
                    self?.benchmarkPhase = .cancelled
                    self?.benchmarkProgress = 0
                    self?.presentToast("Benchmark stopped — temporary file cleaned")
                }
            } catch {
                await MainActor.run { [weak self] in
                    self?.activeCancelBox = nil
                    self?.benchmarkPhase = .failed
                    self?.benchmarkProgress = 0
                    self?.benchmarkErrorMessage = error.localizedDescription
                }
            }
        }
    }

    func stopSpeedBenchmark() {
        activeCancelBox?.cancel()
        benchmarkPhase = .cleaningUp
    }

    func clearBenchmarkHistory() {
        benchmarkHistory.removeAll()
        lastBenchmarkResult = nil
        presentToast("Cleared benchmark results table")
    }

    // MARK: - Pasted smartctl Decoder & Reports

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
        activeSection = .health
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
        presentToast("Copied 2x Retina SSD Health Card PNG")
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
        presentToast("Copied Markdown S.M.A.R.T. & Lifespan report")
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
        self.drives = updated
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
