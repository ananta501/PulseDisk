import CPulseDiskBridge
import Foundation

public struct CollectedTelemetryBundle: Sendable {
    public let drives: [DriveSnapshot]
    public let topWriters: [ProcessWriteSummary]
    public let runtime: SystemRuntimeSummary

    public init(drives: [DriveSnapshot], topWriters: [ProcessWriteSummary], runtime: SystemRuntimeSummary) {
        self.drives = drives
        self.topWriters = topWriters
        self.runtime = runtime
    }
}

public enum MacSystemTelemetryCollector {
    /// Collects strictly read-only hardware, APFS volume, kernel driver, swap, and per-process disk write telemetry.
    /// Never modifies, mounts, unmounts, repairs, self-tests, or writes to any disk.
    public static func collectAllReadOnly(
        previousSnapshotsByIdentity: [String: DriveSnapshot] = [:]
    ) -> CollectedTelemetryBundle {
        let smartctlInstall = SmartctlReadOnlyPolicy.locateSmartctlInstallation()
        let smartctlPath = smartctlInstall?.executablePath

        // 1. System boot time, M-series chip brand, unified RAM, and swap usage
        var sysRec = PDSystemTelemetry()
        _ = pd_read_system_boot_and_swap(&sysRec)
        let now = Date()
        let bootDate = sysRec.boot_epoch_seconds > 0
            ? Date(timeIntervalSince1970: TimeInterval(sysRec.boot_epoch_seconds))
            : now.addingTimeInterval(-3600)
        let uptimeSeconds = max(60, now.timeIntervalSince(bootDate))

        // 2. Per-process disk writes since boot (Activity Monitor Disk tab equivalent)
        var procBuffer = [PDProcessDiskRecord](repeating: PDProcessDiskRecord(), count: 40)
        var sumProcWritten: UInt64 = 0
        var sumProcRead: UInt64 = 0
        let procCount = Int(pd_read_process_disk_io(&procBuffer, Int32(procBuffer.count), &sumProcWritten, &sumProcRead))

        var writers: [ProcessWriteSummary] = []
        writers.reserveCapacity(procCount)
        for i in 0..<procCount {
            let rec = procBuffer[i]
            let name = cString(rec.name)
            let path = cString(rec.executable_path)
            writers.append(
                ProcessWriteSummary(
                    pid: rec.pid,
                    processName: name.isEmpty ? "Process \(rec.pid)" : name,
                    executablePath: path,
                    bytesWritten: rec.bytes_written,
                    bytesRead: rec.bytes_read
                )
            )
        }

        let chipBrand = nonEmpty(cString(sysRec.chip_brand)) ?? "Apple Silicon (arm64)"
        let osVer = nonEmpty(cString(sysRec.macos_version)) ?? ""
        let bPath = Bundle.main.bundlePath
        let translocated = bPath.contains("/AppTranslocation/")
        let inApps = bPath.hasPrefix("/Applications/") || bPath.hasPrefix((NSHomeDirectory() as NSString).appendingPathComponent("Applications"))

        let runtime = SystemRuntimeSummary(
            bootDate: bootDate,
            uptimeSeconds: uptimeSeconds,
            physicalRAMBytes: sysRec.physical_ram_bytes,
            swapTotalBytes: sysRec.swap_total_bytes,
            swapUsedBytes: sysRec.swap_used_bytes,
            swapFreeBytes: sysRec.swap_free_bytes,
            swapEncrypted: sysRec.swap_encrypted,
            sumProcessBytesWritten: sumProcWritten,
            sumProcessBytesRead: sumProcRead,
            smartctlPath: smartctlPath,
            drivedbPath: smartctlInstall?.drivedbPath,
            isEmbeddedSmartctl: smartctlInstall?.isEmbeddedInApp ?? false,
            chipBrand: chipBrand,
            cpuCoreCount: max(1, Int(sysRec.cpu_core_count)),
            macOSVersion: osVer,
            isArm64Native: sysRec.is_arm64_native,
            isRosettaTranslated: sysRec.is_rosetta_translated,
            bundlePath: bPath,
            isAppTranslocated: translocated,
            isInstalledInApplications: inApps,
            macSetupDate: readMacSetupDate()
        )

        // 3. Mounted volumes, each mapped to the PHYSICAL disk it lives on (APFS disk3s1s1 -> disk0).
        let rootSpace = readVolumeCapacity(at: URL(fileURLWithPath: "/"))
        let volumesByDisk = readMountedVolumesByPhysicalDisk()

        // 4. Native Apple IOKit NVMe SMART + Whole-Disk Media enumeration
        var nvmeBuffer = [PDNVMeDeviceRecord](repeating: PDNVMeDeviceRecord(), count: 16)
        let nvmeCount = Int(pd_read_nvme_smart_devices(&nvmeBuffer, Int32(nvmeBuffer.count)))

        var mediaBuffer = [PDNVMeDeviceRecord](repeating: PDNVMeDeviceRecord(), count: 16)
        let mediaCount = Int(pd_read_whole_disk_media(&mediaBuffer, Int32(mediaBuffer.count)))

        var rawRecords: [PDNVMeDeviceRecord] = Array(nvmeBuffer.prefix(nvmeCount))
        let existingBSDs = Set(rawRecords.map { cString($0.bsd_name) })
        for idx in 0..<mediaCount {
            let m = mediaBuffer[idx]
            let bsd = cString(m.bsd_name)
            if !existingBSDs.contains(bsd) {
                rawRecords.append(m)
            }
        }

        let rootIsMapped = volumesByDisk.values.contains { $0.contains(where: \.isRoot) }
        var rootFallbackUsed = false

        if rawRecords.isEmpty {
            var fallback = PDNVMeDeviceRecord()
            writeCString("disk0", into: &fallback.bsd_name)
            writeCString("Apple Internal SSD", into: &fallback.model)
            fallback.is_internal = true
            fallback.temperature_celsius = -1
            fallback.capacity_bytes = rootSpace.total
            rawRecords.append(fallback)
        }

        // 5. Probe smartctl concurrently across multiple drives (when > 1), then merge & evaluate health
        let smartctlReports = querySmartctlReports(
            for: rawRecords,
            executablePath: smartctlPath,
            drivedbPath: smartctlInstall?.drivedbPath
        )

        var snapshots: [DriveSnapshot] = []
        snapshots.reserveCapacity(rawRecords.count)
        for (idx, rec) in rawRecords.enumerated() {
            let bsd = cString(rec.bsd_name).isEmpty ? "disk0" : cString(rec.bsd_name)
            let iokitModel = cleanMediaSuffix(cString(rec.model))
            let iokitSerial = cString(rec.serial)
            let iokitFirmware = cString(rec.firmware)
            let iokitInterconnect = cString(rec.interconnect)

            let smartctlReport = smartctlReports[idx]

            let iokitBytesRead: UInt64? = rec.smart_valid ? (rec.data_units_read * StorageFormatter.nvmeDataUnitBytes) : nil
            let iokitBytesWritten: UInt64? = rec.smart_valid ? (rec.data_units_written * StorageFormatter.nvmeDataUnitBytes) : nil

            let dualCheck: (status: DualSourceVerificationStatus, detail: String?) = {
                guard rec.smart_valid, let report = smartctlReport else {
                    return (.singleSource, nil)
                }
                return crossCheckDualSources(
                    iokitPercentageUsed: Int(rec.percentage_used),
                    iokitAvailableSpare: Int(rec.available_spare),
                    iokitMediaErrors: rec.media_errors,
                    iokitCriticalWarning: rec.critical_warning,
                    iokitTemperatureCelsius: rec.temperature_celsius >= 0 ? Int(rec.temperature_celsius) : nil,
                    iokitBytesWritten: iokitBytesWritten,
                    smartctl: report
                )
            }()

            let source: CollectorSource
            if rec.smart_valid && smartctlReport != nil {
                source = dualCheck.status == .verified ? .dualVerified : .smartctlJSON
            } else if smartctlReport != nil {
                source = .smartctlJSON
            } else if rec.smart_valid {
                source = .appleIOKitNVMe
            } else {
                source = .macOSFallback
            }

            let model = nonEmpty(smartctlReport?.model) ?? nonEmpty(iokitModel) ?? "Apple Internal SSD"
            let serial = nonEmpty(smartctlReport?.serial) ?? iokitSerial
            let firmware = nonEmpty(smartctlReport?.firmware) ?? iokitFirmware
            let interconnect = nonEmpty(iokitInterconnect) ?? (rec.is_internal ? "Apple Fabric (NVMe)" : "External Bus")

            // Only volumes that physically live on THIS disk. Never borrow another disk's volume,
            // never invent free space for an unmounted disk.
            let diskCapacity = max(rec.capacity_bytes, smartctlReport?.capacityBytes ?? 0)
            let volume: MountedVolumeInfo? = {
                if let vols = volumesByDisk[bsd], !vols.isEmpty {
                    return vols.first(where: \.isRoot) ?? vols.max(by: { $0.total < $1.total })
                }
                // Safety net: if IOKit could not map "/" to any disk, give it to the first internal non-removable disk.
                if !rootIsMapped, !rootFallbackUsed, rec.is_internal, !rec.is_removable, rootSpace.total > 0 {
                    rootFallbackUsed = true
                    return MountedVolumeInfo(name: rootSpace.name, path: "/", total: rootSpace.total, available: rootSpace.available, isRoot: true)
                }
                return nil
            }()
            let volumeName: String = {
                if let v = volume, !v.name.isEmpty { return v.name }
                if volume?.isRoot == true { return "Macintosh HD" }
                return model
            }()

            let completeness: TelemetryCompleteness = {
                if smartctlReport?.usbBridgeBlocked == true && !rec.smart_valid {
                    return .usbBridgeBlocked
                }
                if rec.smart_valid || (smartctlReport?.percentageUsed != nil) || (smartctlReport?.totalBytesWritten != nil) {
                    return .fullSMART
                }
                if smartctlReport?.smartPassed != nil {
                    return .partialSMART
                }
                if !rec.is_internal && smartctlPath != nil {
                    return .usbBridgeBlocked
                }
                return .basicOSOnly
            }()

            let identity = buildStableDiskIdentity(
                model: model,
                serial: serial,
                capacity: diskCapacity,
                isInternal: rec.is_internal,
                bsdName: bsd
            )

            var draft = DriveSnapshot(
                diskIdentity: identity,
                bsdName: bsd,
                volumeName: volumeName,
                model: model,
                serialNumber: serial,
                firmware: firmware,
                interconnect: interconnect,
                protocolKind: smartctlReport?.protocolKind ?? (rec.is_internal ? .nvme : .usbBridge),
                isInternal: rec.is_internal,
                isReferenceProfile: false,
                capturedAt: now,
                source: source,
                completeness: completeness,
                totalCapacityBytes: max(diskCapacity, volume?.total ?? 0),
                availableCapacityBytes: volume?.available ?? 0,
                // Kernel block-driver counters only. (Per-app sums miss root daemons and include other disks.)
                bootBytesRead: rec.boot_bytes_read,
                bootBytesWritten: rec.boot_bytes_written,
                smartOverallPassed: smartctlReport?.smartPassed ?? (rec.smart_valid ? (rec.critical_warning == 0) : nil),
                criticalWarningBits: smartctlReport?.criticalWarning ?? (rec.smart_valid ? rec.critical_warning : nil),
                temperatureCelsius: smartctlReport?.temperatureCelsius ?? (rec.temperature_celsius >= 0 ? Int(rec.temperature_celsius) : nil),
                availableSparePercent: smartctlReport?.availableSpare ?? (rec.smart_valid ? Int(rec.available_spare) : nil),
                availableSpareThresholdPercent: smartctlReport?.availableSpareThreshold ?? (rec.smart_valid ? Int(rec.available_spare_threshold) : nil),
                percentageUsed: smartctlReport?.percentageUsed ?? (rec.smart_valid ? Int(rec.percentage_used) : nil),
                totalBytesRead: smartctlReport?.totalBytesRead ?? iokitBytesRead,
                totalBytesWritten: smartctlReport?.totalBytesWritten ?? iokitBytesWritten,
                hostReadCommands: smartctlReport?.hostReadCommands ?? (rec.smart_valid ? rec.host_read_commands : nil),
                hostWriteCommands: smartctlReport?.hostWriteCommands ?? (rec.smart_valid ? rec.host_write_commands : nil),
                powerOnHours: smartctlReport?.powerOnHours ?? (rec.smart_valid ? rec.power_on_hours : nil),
                powerCycles: smartctlReport?.powerCycles ?? (rec.smart_valid ? rec.power_cycles : nil),
                unsafeShutdowns: smartctlReport?.unsafeShutdowns ?? (rec.smart_valid ? rec.unsafe_shutdowns : nil),
                mediaAndIntegrityErrors: smartctlReport?.mediaErrors ?? (rec.smart_valid ? rec.media_errors : nil),
                errorLogEntries: smartctlReport?.errorLogEntries ?? (rec.smart_valid ? rec.error_log_entries : nil),
                crcErrorCount: smartctlReport?.crcErrorCount,
                reallocatedSectors: smartctlReport?.reallocatedSectors,
                reportedUncorrectable: smartctlReport?.reportedUncorrectable,
                pendingSectors: smartctlReport?.pendingSectors,
                offlineUncorrectable: smartctlReport?.offlineUncorrectable,
                failingAttributes: smartctlReport.map { $0.failingAttributes.isEmpty ? nil : $0.failingAttributes } ?? nil,
                freeSpaceKnown: volume != nil,
                volumeCapacityBytes: volume?.total,
                mountPath: volume?.path,
                dualSourceVerification: dualCheck.status,
                dualSourceMismatchDetail: dualCheck.detail
            )

            DriveHealthEvaluator.evaluate(
                snapshot: &draft,
                previousSnapshot: previousSnapshotsByIdentity[identity],
                runtime: runtime
            )
            snapshots.append(draft)
        }

        return CollectedTelemetryBundle(drives: snapshots, topWriters: writers, runtime: runtime)
    }

    /// Actively cross-checks Apple IOKit NVMe SMART counters against `smartctl` JSON counters.
    /// Allows minor live-tick drift (±3 °C temp, 2% or 10 GB bytes written) between the two reads.
    public static func crossCheckDualSources(
        iokitPercentageUsed: Int?,
        iokitAvailableSpare: Int?,
        iokitMediaErrors: UInt64?,
        iokitCriticalWarning: UInt8?,
        iokitTemperatureCelsius: Int?,
        iokitBytesWritten: UInt64?,
        smartctl: ParsedSmartctlReport
    ) -> (status: DualSourceVerificationStatus, detail: String?) {
        var diffs: [String] = []

        if let a = iokitPercentageUsed, let b = smartctl.percentageUsed, abs(a - b) > 1 {
            diffs.append("wear % (IOKit \(a)% vs smartctl \(b)%)")
        }
        if let a = iokitAvailableSpare, let b = smartctl.availableSpare, abs(a - b) > 1 {
            diffs.append("spare % (IOKit \(a)% vs smartctl \(b)%)")
        }
        if let a = iokitMediaErrors, let b = smartctl.mediaErrors, a != b {
            diffs.append("media errors (IOKit \(a) vs smartctl \(b))")
        }
        if let a = iokitCriticalWarning, let b = smartctl.criticalWarning, a != b {
            diffs.append("critical warning (IOKit 0x\(String(format: "%02X", a)) vs smartctl 0x\(String(format: "%02X", b)))")
        }
        if let a = iokitTemperatureCelsius, let b = smartctl.temperatureCelsius, abs(a - b) > 4 {
            diffs.append("temperature (IOKit \(a) °C vs smartctl \(b) °C)")
        }
        if let a = iokitBytesWritten, let b = smartctl.totalBytesWritten, a > 0 && b > 0 {
            let delta = a > b ? (a - b) : (b - a)
            let tol = max(UInt64(10_000_000_000), max(a, b) / 50) // 10 GB or 2%
            if delta > tol {
                diffs.append("TBW (IOKit \(StorageFormatter.bytes(a)) vs smartctl \(StorageFormatter.bytes(b)))")
            }
        }

        if diffs.isEmpty {
            return (.verified, nil)
        }
        return (.mismatch, "Discrepancy between Apple IOKit and smartctl: " + diffs.joined(separator: ", "))
    }

    /// Lightweight read-only temperature probe for a single physical BSD disk (e.g. end of a benchmark cycle).
    /// Queries Apple IOKit NVMe SMART directly (~1-2 ms, zero subprocesses, zero process scan); falls back to
    /// a single-disk smartctl probe only for non-NVMe external drives that aren't in the IOKit NVMe list.
    public static func readTemperatureCelsius(forBSD bsdName: String) -> Int? {
        var nvmeBuffer = [PDNVMeDeviceRecord](repeating: PDNVMeDeviceRecord(), count: 16)
        let nvmeCount = Int(pd_read_nvme_smart_devices(&nvmeBuffer, Int32(nvmeBuffer.count)))
        for i in 0..<nvmeCount {
            let rec = nvmeBuffer[i]
            let bsd = cString(rec.bsd_name)
            if bsd == bsdName {
                return rec.temperature_celsius >= 0 ? Int(rec.temperature_celsius) : nil
            }
        }
        guard let install = SmartctlReadOnlyPolicy.locateSmartctlInstallation() else {
            return nil
        }
        return SmartctlReadOnlyRunner.queryDiskReadOnly(
            executablePath: install.executablePath,
            drivedbPath: install.drivedbPath,
            bsdName: bsdName,
            isInternal: false,
            timeoutSeconds: 4
        )?.temperatureCelsius
    }

    private final class ConcurrentReportBox: @unchecked Sendable {
        private let lock = NSLock()
        private var reports: [ParsedSmartctlReport?]

        init(count: Int) {
            self.reports = Array(repeating: nil, count: count)
        }

        func set(_ index: Int, _ report: ParsedSmartctlReport?) {
            lock.lock()
            reports[index] = report
            lock.unlock()
        }

        func snapshot() -> [ParsedSmartctlReport?] {
            lock.lock()
            defer { lock.unlock() }
            return reports
        }
    }

    private struct SmartctlProbeJob: Sendable {
        let bsd: String
        let isInternal: Bool
        let cacheKey: String
    }

    private static func querySmartctlReports(
        for rawRecords: [PDNVMeDeviceRecord],
        executablePath: String?,
        drivedbPath: String?
    ) -> [ParsedSmartctlReport?] {
        guard let bin = executablePath, !rawRecords.isEmpty else {
            return Array(repeating: nil, count: rawRecords.count)
        }

        let jobs: [SmartctlProbeJob] = rawRecords.map { rec in
            let rawBSD = cString(rec.bsd_name)
            let bsd = rawBSD.isEmpty ? "disk0" : rawBSD
            let model = cleanMediaSuffix(cString(rec.model))
            let serial = cString(rec.serial)
            return SmartctlProbeJob(
                bsd: bsd,
                isInternal: rec.is_internal,
                cacheKey: "\(model)|\(serial)|\(rec.capacity_bytes)"
            )
        }

        if jobs.count == 1 {
            let job = jobs[0]
            return [
                SmartctlReadOnlyRunner.queryDiskReadOnly(
                    executablePath: bin,
                    drivedbPath: drivedbPath,
                    bsdName: job.bsd,
                    isInternal: job.isInternal,
                    cacheKey: job.cacheKey
                )
            ]
        }

        let box = ConcurrentReportBox(count: jobs.count)
        DispatchQueue.concurrentPerform(iterations: jobs.count) { idx in
            let job = jobs[idx]
            let report = SmartctlReadOnlyRunner.queryDiskReadOnly(
                executablePath: bin,
                drivedbPath: drivedbPath,
                bsdName: job.bsd,
                isInternal: job.isInternal,
                cacheKey: job.cacheKey
            )
            box.set(idx, report)
        }
        return box.snapshot()
    }

    /// Converts a pasted `smartctl` report (JSON or plain text) into a full evaluated DriveSnapshot!
    public static func snapshotFromPastedSmartctl(
        _ rawText: String,
        runtime: SystemRuntimeSummary? = nil
    ) -> DriveSnapshot? {
        guard let parsed = SmartctlOutputParser.parse(rawText, fallbackBSDName: "disk-imported") else {
            return nil
        }
        let cap = parsed.capacityBytes // 0 = unknown; never invent a size
        var snap = DriveSnapshot(
            diskIdentity: "pasted-\(parsed.model)-\(parsed.serial)",
            bsdName: parsed.bsdName,
            volumeName: parsed.model.isEmpty ? "Imported SMART Report" : parsed.model,
            model: parsed.model.isEmpty ? "Imported Drive" : parsed.model,
            serialNumber: parsed.serial,
            firmware: parsed.firmware,
            interconnect: parsed.protocolKind.displayTitle,
            protocolKind: parsed.protocolKind,
            isInternal: false,
            isReferenceProfile: false,
            capturedAt: Date(),
            source: .smartctlPasted,
            completeness: parsed.usbBridgeBlocked
                ? .usbBridgeBlocked
                : ((parsed.percentageUsed != nil || parsed.totalBytesWritten != nil) ? .fullSMART : .partialSMART),
            totalCapacityBytes: cap,
            availableCapacityBytes: 0,
            smartOverallPassed: parsed.smartPassed,
            criticalWarningBits: parsed.criticalWarning,
            temperatureCelsius: parsed.temperatureCelsius,
            availableSparePercent: parsed.availableSpare,
            availableSpareThresholdPercent: parsed.availableSpareThreshold,
            percentageUsed: parsed.percentageUsed,
            totalBytesRead: parsed.totalBytesRead,
            totalBytesWritten: parsed.totalBytesWritten,
            hostReadCommands: parsed.hostReadCommands,
            hostWriteCommands: parsed.hostWriteCommands,
            powerOnHours: parsed.powerOnHours,
            powerCycles: parsed.powerCycles,
            unsafeShutdowns: parsed.unsafeShutdowns,
            mediaAndIntegrityErrors: parsed.mediaErrors,
            errorLogEntries: parsed.errorLogEntries,
            crcErrorCount: parsed.crcErrorCount,
            reallocatedSectors: parsed.reallocatedSectors,
            reportedUncorrectable: parsed.reportedUncorrectable,
            pendingSectors: parsed.pendingSectors,
            offlineUncorrectable: parsed.offlineUncorrectable,
            failingAttributes: parsed.failingAttributes.isEmpty ? nil : parsed.failingAttributes,
            freeSpaceKnown: false // a pasted report says nothing about this Mac's volumes
        )
        DriveHealthEvaluator.evaluate(snapshot: &snap, previousSnapshot: nil, runtime: runtime)
        return snap
    }

    // MARK: - Private Read-Only Helpers

    struct MountedVolumeInfo {
        let name: String
        let path: String
        let total: UInt64
        let available: UInt64
        let isRoot: Bool
    }

    /// Volume size and REAL free space (statfs free blocks). Purgeable space is excluded on purpose:
    /// those blocks still hold data, so the SSD cannot use them for wear-levelling until macOS purges them.
    private static func readVolumeCapacity(at url: URL) -> (name: String, total: UInt64, available: UInt64) {
        let keys: Set<URLResourceKey> = [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey]
        guard let values = try? url.resourceValues(forKeys: keys) else {
            return ("", 0, 0)
        }
        let total = UInt64(max(0, values.volumeTotalCapacity ?? 0))
        let avail = UInt64(max(0, values.volumeAvailableCapacity ?? 0))
        return (values.volumeName ?? "", total, total > 0 ? min(total, avail) : avail)
    }

    /// Every mounted local volume (including "/"), grouped by the physical whole disk it lives on.
    private static func readMountedVolumesByPhysicalDisk() -> [String: [MountedVolumeInfo]] {
        let keys: [URLResourceKey] = [.volumeIsLocalKey, .volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityKey]
        var urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        if !urls.contains(where: { $0.path == "/" }) {
            urls.insert(URL(fileURLWithPath: "/"), at: 0)
        }

        var result: [String: [MountedVolumeInfo]] = [:]
        for url in urls {
            if let rv = try? url.resourceValues(forKeys: [.volumeIsLocalKey]), rv.volumeIsLocal == false {
                continue // network shares
            }
            guard let device = mountedFromDevice(path: url.path),
                  let physical = physicalWholeDisk(forBSD: device) else { continue }
            let cap = readVolumeCapacity(at: url)
            guard cap.total > 0 else { continue }
            let isRoot = (url.path == "/")
            result[physical, default: []].append(
                MountedVolumeInfo(name: cap.name, path: url.path, total: cap.total, available: cap.available, isRoot: isRoot)
            )
        }
        return result
    }

    /// `statfs` -> "/dev/disk3s1s1" -> "disk3s1s1".
    private static func mountedFromDevice(path: String) -> String? {
        var st = statfs()
        guard statfs(path, &st) == 0 else { return nil }
        var raw = st.f_mntfromname
        let capacity = MemoryLayout.size(ofValue: raw)
        let from = withUnsafePointer(to: &raw) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: capacity) {
                String(cString: $0)
            }
        }
        guard from.hasPrefix("/dev/disk") else { return nil }
        return String(from.dropFirst("/dev/".count))
    }

    /// Maps any BSD node to its physical whole disk via the IOKit service plane (APFS-aware).
    public static func physicalWholeDisk(forBSD bsd: String) -> String? {
        var buf = [CChar](repeating: 0, count: 64)
        guard pd_physical_whole_disk_for_bsd(bsd, &buf, Int32(buf.count)) == 1 else { return nil }
        let name = String(cString: buf)
        return name.isEmpty ? nil : name
    }

    /// Physical whole disk that holds the folder at `path` (used to label and temperature-match speed tests).
    public static func physicalWholeDisk(forPath path: String) -> String? {
        guard let device = mountedFromDevice(path: path) else { return nil }
        return physicalWholeDisk(forBSD: device)
    }

    /// When Setup Assistant finished on this Mac. Readable without privileges; nil if unavailable.
    /// When this Mac was first set up. `.AppleSetupDone` is recreated by every major macOS
    /// upgrade, so on its own it makes an old Mac look weeks old. InstallHistory.plist keeps
    /// every install back to first setup (and is not copied by Migration Assistant), so the
    /// earliest plausible date across both sources is used.
    /// Cached once per app launch because a Mac's initial setup date never changes at runtime.
    private static let cachedMacSetupDate: Date? = macSetupDateCandidates().map { $0.date }.min()

    private static func readMacSetupDate() -> Date? {
        cachedMacSetupDate
    }

    public static func macSetupDateCandidates() -> [(source: String, date: Date)] {
        let floor = Date(timeIntervalSince1970: 1_262_304_000) // 2010-01-01
        let now = Date()
        func plausible(_ d: Date?) -> Date? {
            guard let d, d > floor, d < now else { return nil }
            return d
        }
        var out: [(source: String, date: Date)] = []
        if let attrs = try? FileManager.default.attributesOfItem(atPath: "/var/db/.AppleSetupDone"),
           let d = plausible((attrs[.creationDate] as? Date) ?? (attrs[.modificationDate] as? Date)) {
            out.append(("AppleSetupDone", d))
        }
        if let data = FileManager.default.contents(atPath: "/Library/Receipts/InstallHistory.plist"),
           let items = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [[String: Any]] {
            let dates = items.compactMap { plausible($0["date"] as? Date) }
            if let first = dates.min() {
                out.append(("InstallHistory", first))
            }
        }
        return out
    }

    private static func buildStableDiskIdentity(
        model: String,
        serial: String,
        capacity: UInt64,
        isInternal: Bool,
        bsdName: String
    ) -> String {
        if !serial.isEmpty {
            return "\(model)|\(serial)"
        }
        return "\(isInternal ? "internal" : "external")|\(model)|\(capacity > 0 ? String(capacity) : bsdName)"
    }

    private static func cleanMediaSuffix(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasSuffix(" Media") {
            s.removeLast(" Media".count)
        }
        return s
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let v = value?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty else {
            return nil
        }
        return v
    }

    private static func cString<T>(_ tuple: T) -> String {
        var copy = tuple
        return withUnsafePointer(to: &copy) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: MemoryLayout<T>.size) { cPtr in
                String(cString: cPtr)
            }
        }
    }

    private static func writeCString<T>(_ text: String, into tuple: inout T) {
        let utf8 = Array(text.utf8CString)
        withUnsafeMutableBytes(of: &tuple) { rawBuf in
            let cap = rawBuf.count
            guard cap > 0 else { return }
            let count = min(cap - 1, max(0, utf8.count - 1))
            for i in 0..<count {
                rawBuf[i] = UInt8(bitPattern: utf8[i])
            }
            rawBuf[count] = 0
        }
    }
}
