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
            if oldValue.useCustomOwnedDays != preferences.useCustomOwnedDays
                || oldValue.customOwnedDays != preferences.customOwnedDays
                || oldValue.useScenarioWriteOverride != preferences.useScenarioWriteOverride
                || oldValue.scenarioWriteGBPerDay != preferences.scenarioWriteGBPerDay
                || oldValue.useCustomRatedTBW != preferences.useCustomRatedTBW
                || oldValue.customRatedTBW != preferences.customRatedTBW {
                invalidateProjectionCaches()
            }
            if !oldValue.enableHealthNotifications && preferences.enableHealthNotifications {
                HealthNotificationManager.shared.requestPermissionIfNeeded()
                HealthNotificationManager.shared.evaluateAndNotify(drives: drives, preferences: preferences)
            }
        }
    }

    @Published var systemIsDark: Bool = true
    @Published var activeSection: DashboardSection = .health

    @Published private(set) var drives: [DriveSnapshot] = [] {
        didSet { invalidateDerivedCaches() }
    }
    @Published var selectedDriveID: String = "" {
        didSet { invalidateSelectedDriveCaches() }
    }
    @Published var expandedIndicatorID: String? = "percentage_used"

    @Published private(set) var topWriters: [ProcessWriteSummary] = []
    @Published private(set) var runtime: SystemRuntimeSummary? = nil {
        didSet { invalidateProjectionCaches() }
    }
    @Published private(set) var historySnapshots: [DriveSnapshot] = [] {
        didSet { invalidateProjectionCaches() }
    }

    // Speed Benchmark State (Strictly User-Initiated)
    @Published var benchmarkStressSize: BenchmarkStressSize = .standard1GB {
        didSet { invalidatePreflightCache() }
    }
    @Published var continuousBenchmarkLoop: Bool = false
    @Published private(set) var benchmarkLoopCycle: Int = 0
    @Published var benchmarkTargetURL: URL? = nil {
        didSet { invalidatePreflightCache() }
    }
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

    // Opt-In Update Checker & Launch at Login
    @Published private(set) var availableUpdate: AvailableAppUpdate? = nil
    @Published var isCheckingForUpdates: Bool = false
    @Published var isInstallingUpdate: Bool = false
    @Published var updateStatusMessage: String? = nil
    @Published var launchAtLoginEnabled: Bool = false

    var onPresentMainWindowRequested: (() -> Void)?
    var onAppearanceChanged: (() -> Void)?
    var onMenuBarNeedsRefresh: (() -> Void)?
    var onToggleZoomRequested: (() -> Void)?

    private let historyStore = SnapshotHistoryStore()
    private var refreshTimer: Timer?
    private var workspaceObservers: [NSObjectProtocol] = []
    private var refreshInFlight = false
    private var pendingRefresh: (record: Bool, toast: Bool)? = nil
    private var importedSnapshots: [DriveSnapshot] = []
    private var activeCancelBox: AtomicCancelBox? = nil

    // Memoized derived caches (invalidated when underlying telemetry/selection/preferences change)
    private var hasCachedPrimaryProjection = false
    private var cachedPrimaryProjectionValue: LifespanProjection? = nil
    private var cachedCurrentProjectionValue: LifespanProjection? = nil
    private var hasCachedPreflightBlocker = false
    private var cachedPreflightBlockerValue: String? = nil

    private func invalidateProjectionCaches() {
        hasCachedPrimaryProjection = false
        cachedPrimaryProjectionValue = nil
        cachedCurrentProjectionValue = nil
    }

    private func invalidatePreflightCache() {
        hasCachedPreflightBlocker = false
        cachedPreflightBlockerValue = nil
    }

    private func invalidateSelectedDriveCaches() {
        cachedCurrentProjectionValue = nil
        invalidatePreflightCache()
    }

    private func invalidateDerivedCaches() {
        invalidateProjectionCaches()
        invalidatePreflightCache()
    }

    init() {
        self.preferences = AppPreferences.load()
        self.launchAtLoginEnabled = LaunchAtLoginManager.isEnabled
        DiskSpeedBenchmarkService.cleanupStaleBenchmarkFiles()
        refreshSystemAppearance()
        self.historySnapshots = historyStore.loadSnapshots()
        refreshTelemetry(recordToHistory: true)
        startBackgroundRefreshTimer()
        observeVolumeMountEvents()
        if preferences.checkForUpdatesOnLaunch {
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                self?.checkForUpdates(userInitiated: false)
            }
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        let actual = LaunchAtLoginManager.setEnabled(enabled)
        launchAtLoginEnabled = actual
        if enabled && !actual {
            presentToast("Install PulseDisk.app in /Applications to enable Launch at Login")
        } else {
            presentToast(actual ? "PulseDisk will launch at login" : "Launch at login disabled")
        }
    }

    func checkForUpdates(userInitiated: Bool) {
        guard !isCheckingForUpdates else { return }
        isCheckingForUpdates = true
        if userInitiated {
            updateStatusMessage = "Checking GitHub Releases…"
        }
        Task { @MainActor [weak self] in
            let result = await UpdateCheckerService.checkLatestRelease()
            guard let self else { return }
            self.isCheckingForUpdates = false
            switch result {
            case .updateAvailable(let update):
                self.availableUpdate = update
                self.updateStatusMessage = "PulseDisk v\(update.version) is available!"
                if userInitiated {
                    self.presentToast("Update available: PulseDisk v\(update.version)")
                }
            case .upToDate(let current):
                self.availableUpdate = nil
                self.updateStatusMessage = "You're up to date (v\(current))."
                if userInitiated {
                    self.presentToast("PulseDisk v\(current) is up to date")
                }
            case .failed(let reason):
                self.updateStatusMessage = userInitiated ? "Update check failed: \(reason)" : nil
                if userInitiated {
                    self.presentToast("Could not check for updates")
                }
            }
        }
    }

    func dismissUpdateBanner() {
        availableUpdate = nil
    }

    var updateActionButtonTitle: String {
        AppUpdateInstallerRegistry.active.actionButtonTitle
    }

    func installAvailableUpdate() {
        guard let update = availableUpdate, !isInstallingUpdate else { return }
        if isBenchmarkRunning {
            presentToast("Stop the active Speed Test before installing an update")
            return
        }
        isInstallingUpdate = true
        updateStatusMessage = "Preparing update to v\(update.version)…"

        Task { @MainActor [weak self] in
            do {
                let outcome = try await AppUpdateInstallerRegistry.active.install(update: update) { [weak self] status in
                    Task { @MainActor [weak self] in
                        self?.updateStatusMessage = status
                    }
                }
                guard let self else { return }
                switch outcome {
                case .stagedForRelaunch:
                    try? await Task.sleep(nanoseconds: 150_000_000)
                    NSApp.terminate(nil)
                case .openedExternally:
                    self.isInstallingUpdate = false
                }
            } catch let installErr as AppUpdateInstallError {
                guard let self else { return }
                self.isInstallingUpdate = false
                self.updateStatusMessage = installErr.localizedDescription
                if case .unsupportedInstallLocation = installErr {
                    self.presentToast("Opening .dmg download — drag PulseDisk.app to /Applications")
                    NSWorkspace.shared.open(update.dmgDownloadURL ?? update.releaseURL)
                } else {
                    self.presentToast("Update failed: \(installErr.localizedDescription)")
                }
            } catch {
                guard let self else { return }
                self.isInstallingUpdate = false
                self.updateStatusMessage = "Update failed: \(error.localizedDescription)"
                self.presentToast("Could not install update")
            }
        }
    }

    func safelyEjectExternalDrive(_ drive: DriveSnapshot) {
        if isBenchmarkRunning {
            presentToast("Stop the active Speed Test before ejecting \(drive.volumeName)")
            return
        }
        guard !drive.isInternal, let mountPath = drive.mountPath else {
            presentToast("\(drive.volumeName) is not mounted")
            return
        }
        let url = URL(fileURLWithPath: mountPath)
        do {
            try NSWorkspace.shared.unmountAndEjectDevice(at: url)
            presentToast("Safely ejected \(drive.volumeName)")
            selectPrimaryInternalDrive()
            refreshTelemetry(recordToHistory: false, showToast: false)
        } catch {
            presentToast("Could not eject \(drive.volumeName): \(error.localizedDescription)")
        }
    }

    private func observeVolumeMountEvents() {
        let nc = NSWorkspace.shared.notificationCenter
        let handler: @Sendable (Notification) -> Void = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshTelemetry(recordToHistory: false, showToast: false)
            }
        }
        workspaceObservers.append(nc.addObserver(forName: NSWorkspace.didMountNotification, object: nil, queue: .main, using: handler))
        workspaceObservers.append(nc.addObserver(forName: NSWorkspace.didUnmountNotification, object: nil, queue: .main, using: handler))
    }

    deinit {
        refreshTimer?.invalidate()
        let nc = NSWorkspace.shared.notificationCenter
        for token in workspaceObservers {
            nc.removeObserver(token)
        }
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
        if hasCachedPrimaryProjection {
            return cachedPrimaryProjectionValue
        }
        let computed: LifespanProjection?
        if let primary = primaryHardwareDrive {
            let hist = historySnapshots.filter { $0.diskIdentity == primary.diskIdentity }
            computed = LifespanProjector.project(
                snapshot: primary,
                historyForDisk: hist,
                runtime: runtime
            )
        } else {
            computed = nil
        }
        cachedPrimaryProjectionValue = computed
        hasCachedPrimaryProjection = true
        return computed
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
        if let cached = cachedCurrentProjectionValue {
            return cached
        }
        let computed: LifespanProjection
        if let drive = selectedDrive {
            computed = LifespanProjector.project(
                snapshot: drive,
                historyForDisk: historyForSelectedDrive,
                runtime: runtime,
                userOwnedDaysOverride: preferences.useCustomOwnedDays ? preferences.customOwnedDays : nil,
                customDailyWriteGBOverride: preferences.useScenarioWriteOverride ? preferences.scenarioWriteGBPerDay : nil,
                customRatedTBWOverrideTB: preferences.useCustomRatedTBW ? preferences.customRatedTBW : nil
            )
        } else {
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
            computed = LifespanProjector.project(snapshot: fallback, runtime: runtime)
        }
        cachedCurrentProjectionValue = computed
        return computed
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
            return DiskSpeedBenchmarkService.volumeName(containing: url)
                ?? (url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent)
        }
        guard let drive = selectedDrive else { return "Macintosh HD" }
        if drive.mountPath != nil || drive.isInternal { return drive.volumeName }
        return "Choose a folder…"
    }

    /// Pre-flight check run BEFORE the user clicks START so read-only external drives (e.g. NTFS),
    /// unmounted drives, or nearly-full drives are blocked upfront with a clear explanation.
    /// Cached across SwiftUI body redraws; refreshed whenever selection/target/stress/drives change or on START.
    var benchmarkPreflightBlocker: String? {
        if hasCachedPreflightBlocker {
            return cachedPreflightBlockerValue
        }
        let blocker = computeBenchmarkPreflightBlocker()
        cachedPreflightBlockerValue = blocker
        hasCachedPreflightBlocker = true
        return blocker
    }

    private func computeBenchmarkPreflightBlocker() -> String? {
        let target = resolveBenchmarkTarget()
        if let err = target.error {
            return err
        }

        let dir = target.directory ?? DiskSpeedBenchmarkService.defaultCacheDirectory()
        // For `.PulseDiskBenchmark` on an external volume, inspect the mount root itself before creating anything.
        let checkURL = dir.lastPathComponent == ".PulseDiskBenchmark" ? dir.deletingLastPathComponent() : dir
        let targetLabel = benchmarkTargetDisplayName

        let keys: Set<URLResourceKey> = [.volumeIsReadOnlyKey, .volumeAvailableCapacityKey, .volumeLocalizedFormatDescriptionKey]
        if let rv = try? checkURL.resourceValues(forKeys: keys) {
            if rv.volumeIsReadOnly == true {
                let fs = rv.volumeLocalizedFormatDescription.map { " (\($0))" } ?? ""
                return "\(targetLabel)\(fs) is mounted read-only on macOS, so a write speed test cannot run on it."
            }
            let requiredFree = benchmarkStressSize.totalBytes * 2 + 512_000_000
            if let availInt = rv.volumeAvailableCapacity, availInt >= 0 {
                let avail = UInt64(availInt)
                if avail < requiredFree {
                    return "\(targetLabel) has \(StorageFormatter.bytes(avail, decimals: 1)) free — a \(benchmarkStressSize.rawValue >= 1024 ? "\(benchmarkStressSize.rawValue / 1024) GB" : "\(benchmarkStressSize.rawValue) MB") test needs at least \(StorageFormatter.bytes(requiredFree, decimals: 1)) free."
                }
            }
        }

        if FileManager.default.fileExists(atPath: checkURL.path), Darwin.access(checkURL.path, W_OK) != 0 {
            return "\(targetLabel) is not writable by PulseDisk (read-only or restricted permissions)."
        }

        return nil
    }

    func selectPrimaryInternalDrive() {
        if let internalDrive = drives.first(where: { $0.isInternal && $0.source != .smartctlPasted }) {
            selectedDriveID = internalDrive.diskIdentity
            benchmarkTargetURL = nil
            benchmarkErrorMessage = nil
        }
    }

    /// The folder the speed test will really write to, and the physical disk behind it.
    /// Never silently falls back to the internal SSD when an external drive is selected.
    private func resolveBenchmarkTarget() -> (directory: URL?, physicalBSD: String?, error: String?) {
        if let url = benchmarkTargetURL {
            return (url, MacSystemTelemetryCollector.physicalWholeDisk(forPath: url.path), nil)
        }
        guard let drive = selectedDrive else {
            return (nil, nil, nil) // default app cache on the boot SSD
        }
        if let mount = drive.mountPath {
            return (DiskSpeedBenchmarkService.benchmarkDirectory(onVolumeAt: mount), drive.bsdName, nil)
        }
        if drive.isInternal && drive.source != .smartctlPasted {
            return (nil, drive.bsdName, nil)
        }
        return (nil, nil, "\(drive.volumeName) has no mounted volume to test. Mount it, or choose a folder on it.")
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

    /// Collects telemetry OFF the main thread (smartctl + IOKit + process scan can take seconds,
    /// especially when a USB drive is spinning up), then applies the result on the main actor.
    func refreshTelemetry(recordToHistory: Bool = false, showToast: Bool = false) {
        if refreshInFlight {
            let prev = pendingRefresh
            pendingRefresh = (record: recordToHistory || (prev?.record ?? false), toast: showToast || (prev?.toast ?? false))
            return
        }
        refreshInFlight = true
        isRefreshing = true
        let prevMap = historyStore.latestSnapshotsByIdentity()

        Task.detached(priority: .utility) { [weak self] in
            let bundle = MacSystemTelemetryCollector.collectAllReadOnly(previousSnapshotsByIdentity: prevMap)
            await MainActor.run { [weak self] in
                self?.applyTelemetry(bundle, previous: prevMap, recordToHistory: recordToHistory, showToast: showToast)
            }
        }
    }

    private func applyTelemetry(
        _ bundle: CollectedTelemetryBundle,
        previous prevMap: [String: DriveSnapshot],
        recordToHistory: Bool,
        showToast: Bool
    ) {
        var combined = bundle.drives
        for idx in combined.indices {
            DriveHealthEvaluator.evaluate(
                snapshot: &combined[idx],
                previousSnapshot: prevMap[combined[idx].diskIdentity],
                runtime: bundle.runtime,
                freeSpaceWarningPercent: preferences.freeSpaceWarningPercent,
                tempWarningCelsius: preferences.tempWarningCelsius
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
            // Imported reports are not this Mac's drives: keep them out of the history trend.
            let live = combined.filter { $0.source != .smartctlPasted }
            self.historySnapshots = historyStore.recordSnapshots(live, forceAppend: false)
        }

        isRefreshing = false
        refreshInFlight = false
        onMenuBarNeedsRefresh?()
        HealthNotificationManager.shared.evaluateAndNotify(drives: combined, preferences: preferences)

        if showToast {
            presentToast("Health data refreshed")
        }

        if let next = pendingRefresh {
            pendingRefresh = nil
            refreshTelemetry(recordToHistory: next.record, showToast: next.toast)
        }
    }

    func logManualSnapshot() {
        let live = drives.filter { $0.source != .smartctlPasted }
        self.historySnapshots = historyStore.recordSnapshots(live, forceAppend: true)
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
        benchmarkLoopCycle = 1
        benchmarkPhase = .writingSequential
        benchmarkProgress = 0.02
        liveWriteMBps = 0
        liveReadMBps = 0
        liveRandom4KWriteMBps = 0
        liveRandom4KReadMBps = 0

        invalidatePreflightCache()
        if let blocker = benchmarkPreflightBlocker {
            benchmarkPhase = .failed
            benchmarkProgress = 0
            benchmarkLoopCycle = 0
            benchmarkErrorMessage = blocker
            return
        }

        let target = resolveBenchmarkTarget()
        if let message = target.error {
            benchmarkPhase = .failed
            benchmarkProgress = 0
            benchmarkLoopCycle = 0
            benchmarkErrorMessage = message
            return
        }

        let cancelBox = AtomicCancelBox()
        activeCancelBox = cancelBox

        let targetURL = target.directory
        let targetBSD = target.physicalBSD
        let volName = benchmarkTargetDisplayName
        let stress = benchmarkStressSize

        Task.detached(priority: .userInitiated) { [weak self] in
            let viewModelRef = self
            var cycle = 1
            var lastReadMBps = 0.0
            while !cancelBox.isCancelled {
                let currentCycle = cycle
                let carriedReadMBps = (currentCycle == 1) ? 0.0 : lastReadMBps
                // Handshake beat: on Cycle 1 both dials start at 0; on Cycle 2+ ONLY WRITE resets to 0 while READ holds its previous score!
                await MainActor.run { [weak viewModelRef] in
                    guard let vm = viewModelRef else { return }
                    vm.benchmarkLoopCycle = currentCycle
                    vm.benchmarkPhase = .writingSequential
                    vm.benchmarkProgress = 0.02
                    vm.liveWriteMBps = 0
                    vm.liveReadMBps = carriedReadMBps
                    if currentCycle == 1 {
                        vm.liveRandom4KWriteMBps = 0
                        vm.liveRandom4KReadMBps = 0
                    }
                }
                try? await Task.sleep(nanoseconds: 180_000_000)
                if cancelBox.isCancelled {
                    await MainActor.run { [weak viewModelRef] in
                        viewModelRef?.activeCancelBox = nil
                        viewModelRef?.benchmarkPhase = .cancelled
                        viewModelRef?.benchmarkProgress = 0
                        viewModelRef?.presentToast("Benchmark stopped — temporary file cleaned")
                    }
                    return
                }

                let startTemp: Int? = await MainActor.run { [weak viewModelRef] in
                    viewModelRef?.drives.first(where: { $0.bsdName == targetBSD && $0.source != .smartctlPasted })?.temperatureCelsius
                }

                do {
                    let result = try DiskSpeedBenchmarkService.runBenchmark(
                        targetDirectory: targetURL,
                        targetVolumeName: volName,
                        stressSize: stress,
                        startTempCelsius: startTemp,
                        previousReadMBps: carriedReadMBps,
                        readCurrentTemp: {
                            guard let bsd = targetBSD, startTemp != nil else { return nil }
                            return MacSystemTelemetryCollector.readTemperatureCelsius(forBSD: bsd)
                        },
                        shouldCancel: { cancelBox.isCancelled },
                        onProgress: { [weak viewModelRef] update in
                            Task { @MainActor in
                                guard let vm = viewModelRef else { return }
                                vm.benchmarkPhase = update.phase
                                vm.benchmarkProgress = update.progress
                                vm.liveWriteMBps = update.liveWriteMBps
                                vm.liveReadMBps = update.liveReadMBps
                                vm.liveRandom4KWriteMBps = update.liveRandom4KWriteMBps
                                vm.liveRandom4KReadMBps = update.liveRandom4KReadMBps
                            }
                        }
                    )
                    lastReadMBps = result.sequentialReadMBps

                    let keepLooping: Bool = await MainActor.run { [weak viewModelRef] in
                        guard let vm = viewModelRef else { return false }
                        vm.liveWriteMBps = result.sequentialWriteMBps
                        vm.liveReadMBps = result.sequentialReadMBps
                        vm.liveRandom4KWriteMBps = result.random4KWriteMBps
                        vm.liveRandom4KReadMBps = result.random4KReadMBps
                        vm.lastBenchmarkResult = result
                        vm.benchmarkHistory.insert(result, at: 0)
                        if vm.benchmarkHistory.count > 12 {
                            vm.benchmarkHistory = Array(vm.benchmarkHistory.prefix(12))
                        }
                        vm.onMenuBarNeedsRefresh?()

                        if vm.continuousBenchmarkLoop && !cancelBox.isCancelled {
                            vm.benchmarkProgress = 1.0
                            return true
                        }
                        vm.activeCancelBox = nil
                        vm.benchmarkPhase = .completed
                        vm.benchmarkProgress = 1.0
                        vm.presentToast(String(format: "Speed test done on %@: %.0f MB/s write · %.0f MB/s read", result.targetVolumeName, result.sequentialWriteMBps, result.sequentialReadMBps))
                        return false
                    }

                    if !keepLooping {
                        return
                    }
                    // Brief pause between continuous cycles so the completed cycle's scores are readable.
                    try? await Task.sleep(nanoseconds: 450_000_000)
                    cycle += 1
                } catch DiskBenchmarkError.cancelled {
                    await MainActor.run { [weak viewModelRef] in
                        viewModelRef?.activeCancelBox = nil
                        viewModelRef?.benchmarkPhase = .cancelled
                        viewModelRef?.benchmarkProgress = 0
                        viewModelRef?.presentToast("Benchmark stopped — temporary file cleaned")
                    }
                    return
                } catch {
                    await MainActor.run { [weak viewModelRef] in
                        viewModelRef?.activeCancelBox = nil
                        viewModelRef?.benchmarkPhase = .failed
                        viewModelRef?.benchmarkProgress = 0
                        viewModelRef?.benchmarkErrorMessage = error.localizedDescription
                    }
                    return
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
        preferences.useCustomRatedTBW = false
        preferences.customRatedTBW = 600.0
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
