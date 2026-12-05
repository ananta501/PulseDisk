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
        previousSnapshotsByIdentity: [String: DriveSnapshot] = [:],
        includeReferenceProfiles: Bool = false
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
            isInstalledInApplications: inApps
        )

        // 3. APFS root & mounted external volume capacities via URLResourceValues (strictly read-only)
        let rootSpace = readVolumeCapacity(at: URL(fileURLWithPath: "/"))
        let mountedExternalVolumes = readExternalMountedVolumes()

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

        if rawRecords.isEmpty {
            var fallback = PDNVMeDeviceRecord()
            writeCString("disk0", into: &fallback.bsd_name)
            writeCString("Apple Internal SSD", into: &fallback.model)
            fallback.is_internal = true
            fallback.temperature_celsius = -1
            fallback.capacity_bytes = rootSpace.total
            rawRecords.append(fallback)
        }

        // 5. Merge IOKit + smartmontools JSON (when smartctl is installed) + evaluate health
        var snapshots: [DriveSnapshot] = []
        for rec in rawRecords {
            let bsd = cString(rec.bsd_name).isEmpty ? "disk0" : cString(rec.bsd_name)
            let iokitModel = cleanMediaSuffix(cString(rec.model))
            let iokitSerial = cString(rec.serial)
            let iokitFirmware = cString(rec.firmware)
            let iokitInterconnect = cString(rec.interconnect)

            let smartctlReport: ParsedSmartctlReport? = {
                guard let bin = smartctlPath else { return nil }
                return SmartctlReadOnlyRunner.queryDiskReadOnly(
                    executablePath: bin,
                    drivedbPath: smartctlInstall?.drivedbPath,
                    bsdName: bsd,
                    isInternal: rec.is_internal
                )
            }()

            let source: CollectorSource
            if rec.smart_valid && smartctlReport != nil {
                source = .dualVerified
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

            let volumeMeta: (name: String, total: UInt64, avail: UInt64) = {
                if rec.is_internal {
                    return (
                        name: rootSpace.name.isEmpty ? "Macintosh HD" : rootSpace.name,
                        total: max(rec.capacity_bytes, smartctlReport?.capacityBytes ?? 0, rootSpace.total),
                        avail: rootSpace.available
                    )
                }
                if let ext = mountedExternalVolumes.first {
                    return (
                        name: ext.name,
                        total: max(rec.capacity_bytes, smartctlReport?.capacityBytes ?? 0, ext.total),
                        avail: ext.available
                    )
                }
                let total = max(rec.capacity_bytes, smartctlReport?.capacityBytes ?? 0)
                return (name: model, total: total, avail: total / 2)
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
                return .basicOSOnly
            }()

            let iokitBytesRead: UInt64? = rec.smart_valid ? (rec.data_units_read * StorageFormatter.nvmeDataUnitBytes) : nil
            let iokitBytesWritten: UInt64? = rec.smart_valid ? (rec.data_units_written * StorageFormatter.nvmeDataUnitBytes) : nil

            let identity = buildStableDiskIdentity(
                model: model,
                serial: serial,
                capacity: volumeMeta.total,
                isInternal: rec.is_internal,
                bsdName: bsd
            )

            var draft = DriveSnapshot(
                diskIdentity: identity,
                bsdName: bsd,
                volumeName: volumeMeta.name,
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
                totalCapacityBytes: volumeMeta.total,
                availableCapacityBytes: volumeMeta.avail,
                bootBytesRead: rec.boot_bytes_read > 0 ? rec.boot_bytes_read : (rec.is_internal ? sumProcRead : 0),
                bootBytesWritten: rec.boot_bytes_written > 0 ? rec.boot_bytes_written : (rec.is_internal ? sumProcWritten : 0),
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
                reallocatedSectors: smartctlReport?.reallocatedSectors
            )

            DriveHealthEvaluator.evaluate(
                snapshot: &draft,
                previousSnapshot: previousSnapshotsByIdentity[identity],
                runtime: runtime
            )
            snapshots.append(draft)
        }

        if includeReferenceProfiles {
            snapshots.append(contentsOf: makeVideoReferenceProfiles(runtime: runtime))
        }

        return CollectedTelemetryBundle(drives: snapshots, topWriters: writers, runtime: runtime)
    }

    /// Converts a pasted `smartctl` report (JSON or plain text) into a full evaluated DriveSnapshot!
    public static func snapshotFromPastedSmartctl(
        _ rawText: String,
        runtime: SystemRuntimeSummary? = nil
    ) -> DriveSnapshot? {
        guard let parsed = SmartctlOutputParser.parse(rawText, fallbackBSDName: "disk-imported") else {
            return nil
        }
        let cap = parsed.capacityBytes > 0 ? parsed.capacityBytes : 512_000_000_000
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
            completeness: parsed.usbBridgeBlocked ? .usbBridgeBlocked : .fullSMART,
            totalCapacityBytes: cap,
            availableCapacityBytes: UInt64(Double(cap) * 0.55),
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
            reallocatedSectors: parsed.reallocatedSectors
        )
        DriveHealthEvaluator.evaluate(snapshot: &snap, previousSnapshot: nil, runtime: runtime)
        return snap
    }

    /// Built-in Created Tech Video Reference Profiles (`watch?v=r9MXWjpO7Ao`) for educational comparison.
    public static func makeVideoReferenceProfiles(runtime: SystemRuntimeSummary? = nil) -> [DriveSnapshot] {
        var m1Air = DriveSnapshot(
            diskIdentity: "ref-createdtech-m1-air-256",
            bsdName: "ref0",
            volumeName: "M1 Air 8GB/256GB (Video Heavy Test)",
            model: "APPLE SSD AP0256Q (Created Tech 1-Yr Benchmark)",
            serialNumber: "CTECHM1AIR256",
            firmware: "873.40.4",
            interconnect: "Apple Fabric (NVMe)",
            protocolKind: .nvme,
            isInternal: true,
            isReferenceProfile: true,
            referenceDaysActive: 365.0,
            source: .referenceSample,
            completeness: .referenceProfile,
            totalCapacityBytes: 256_000_000_000,
            availableCapacityBytes: 84_000_000_000,
            bootBytesRead: 1_420_000_000_000,
            bootBytesWritten: 948_000_000_000,
            smartOverallPassed: true,
            criticalWarningBits: 0x00,
            temperatureCelsius: 38,
            availableSparePercent: 100,
            availableSpareThresholdPercent: 99,
            percentageUsed: 7,
            totalBytesRead: 142_000_000_000_000,
            totalBytesWritten: 105_000_000_000_000, // 105 TB in 1 year from video!
            hostReadCommands: 2_840_120_000,
            hostWriteCommands: 2_190_450_000,
            powerOnHours: 3_650,
            powerCycles: 312,
            unsafeShutdowns: 4,
            mediaAndIntegrityErrors: 0,
            errorLogEntries: 0
        )
        DriveHealthEvaluator.evaluate(snapshot: &m1Air, previousSnapshot: nil, runtime: runtime)

        var mbp4TB = DriveSnapshot(
            diskIdentity: "ref-createdtech-mbp-4tb",
            bsdName: "ref1",
            volumeName: "MacBook Pro 4TB (Video Studio Mac)",
            model: "APPLE SSD AP4096R (Created Tech Studio Mac)",
            serialNumber: "CTECHMBP4096",
            firmware: "532.100",
            interconnect: "Apple Fabric (NVMe)",
            protocolKind: .nvme,
            isInternal: true,
            isReferenceProfile: true,
            referenceDaysActive: 60.0,
            source: .referenceSample,
            completeness: .referenceProfile,
            totalCapacityBytes: 4_000_000_000_000,
            availableCapacityBytes: 2_850_000_000_000,
            bootBytesRead: 1_250_000_000_000,
            bootBytesWritten: 948_000_000_000,
            smartOverallPassed: true,
            criticalWarningBits: 0x00,
            temperatureCelsius: 34,
            availableSparePercent: 100,
            availableSpareThresholdPercent: 99,
            percentageUsed: 0,
            totalBytesRead: 8_250_000_000_000,   // 8.25 TB read from video!
            totalBytesWritten: 4_340_000_000_000, // 4.34 TB written from video!
            hostReadCommands: 198_400_000,
            hostWriteCommands: 112_800_000,
            powerOnHours: 480,
            powerCycles: 42,
            unsafeShutdowns: 1,
            mediaAndIntegrityErrors: 0,
            errorLogEntries: 0
        )
        DriveHealthEvaluator.evaluate(snapshot: &mbp4TB, previousSnapshot: nil, runtime: runtime)

        return [m1Air, mbp4TB]
    }

    // MARK: - Private Read-Only Helpers

    private static func readVolumeCapacity(at url: URL) -> (name: String, total: UInt64, available: UInt64) {
        let keys: Set<URLResourceKey> = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        guard let values = try? url.resourceValues(forKeys: keys) else {
            return ("Macintosh HD", 0, 0)
        }
        let name = values.volumeName ?? "Macintosh HD"
        let total = UInt64(max(0, values.volumeTotalCapacity ?? 0))
        let importantAvail = values.volumeAvailableCapacityForImportantUsage ?? 0
        let stdAvail = Int64(values.volumeAvailableCapacity ?? 0)
        let avail = UInt64(max(0, max(importantAvail, stdAvail)))
        return (name, total, min(total > 0 ? total : avail, avail))
    }

    private static func readExternalMountedVolumes() -> [(name: String, total: UInt64, available: UInt64)] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeIsInternalKey,
            .volumeIsLocalKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        guard let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) else {
            return []
        }
        var results: [(String, UInt64, UInt64)] = []
        for url in urls where url.path.hasPrefix("/Volumes/") {
            guard let rv = try? url.resourceValues(forKeys: Set(keys)),
                  rv.volumeIsLocal == true,
                  rv.volumeIsInternal == false else {
                continue
            }
            let cap = readVolumeCapacity(at: url)
            if cap.total > 0 {
                results.append(cap)
            }
        }
        return results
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
