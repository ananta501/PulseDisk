import Foundation
import PulseDiskCore

@main
struct PulseDiskSelfTest {
    private static var passed = 0
    private static var failed = 0
    private static var skipped = 0
    /// GitHub Actions (and most CI) set CI=true. CI runs in a virtual Mac with no real SSD,
    /// so checks that need physical drive hardware are skipped there instead of failing.
    private static let isCI = ProcessInfo.processInfo.environment["CI"] == "true"

    private static func skip(_ message: String) {
        skipped += 1
        print("  [SKIP] \(message) (CI virtual Mac has no physical SSD)")
    }

    private static func approx(_ a: Double?, _ b: Double, _ tol: Double) -> Bool {
        guard let a else { return false }
        return abs(a - b) <= tol
    }

    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        if condition() {
            passed += 1
            print("  [PASS] \(message)")
        } else {
            failed += 1
            fputs("  [FAIL] \(message)\n", stderr)
        }
    }

    static func main() {
        print("==> Running PulseDisk v\(PulseDiskVersion.current) Core, Benchmark & Safety Suite...")

        testReadOnlySmartctlPolicy()
        testSmartctlJSONAndPlainTextParsing()
        testLifespanTrajectoryFormulas()
        testHealthScoringAndCompletenessSeparation()
        testStorageContractBackwardCompatibility()
        testLiveReadOnlySystemTelemetry()
        testSpeedBenchmarkSafetyAndMatrix()
        testATAUnitConversions()
        testFailurePredictorsAndOverflow()
        testHealthRuleCalibration()
        testFreeSpaceHonesty()
        testLifespanAccuracy()
        testLiveVolumeMapping()
        testLiveSpeedBenchmarkIfRequested()
        testHealthAccuracyAndDualSourceVerification()
        testTBWExpectationsCatalogAndDWPD()

        print("\n==> Summary: \(passed) passed, \(failed) failed\(skipped > 0 ? ", \(skipped) skipped (hardware)" : "")")
        if failed > 0 {
            exit(1)
        }
    }

    private static func makeCalibrationDrive() -> DriveSnapshot {
        var snap = DriveSnapshot(
            diskIdentity: "test-apple-nvme-256",
            bsdName: "disk0",
            volumeName: "Macintosh HD",
            model: "APPLE SSD AP0256Q",
            serialNumber: "TESTSERIAL256",
            firmware: "873.40.4",
            interconnect: "Apple Fabric (NVMe)",
            protocolKind: .nvme,
            isInternal: true,
            isReferenceProfile: false,
            referenceDaysActive: 365.0,
            source: .dualVerified,
            completeness: .fullSMART,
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
            totalBytesWritten: 105_000_000_000_000,
            hostReadCommands: 2_840_120_000,
            hostWriteCommands: 2_190_450_000,
            powerOnHours: 3_650,
            powerCycles: 312,
            unsafeShutdowns: 4,
            mediaAndIntegrityErrors: 0,
            errorLogEntries: 0
        )
        DriveHealthEvaluator.evaluate(snapshot: &snap)
        return snap
    }

    private static func testReadOnlySmartctlPolicy() {
        print("\n-- Gate 1: Read-Only smartctl Security & Safety Policy --")
        let valid = try? SmartctlReadOnlyPolicy.buildReadOnlyCommand(
            executablePath: "/opt/homebrew/bin/smartctl",
            diskNode: "disk0",
            bridge: .nvme
        )
        expect(valid?.arguments == ["--json=c", "-a", "-d", "nvme", "/dev/disk0"], "Allows whole-disk read-only NVMe query")
        expect((try? SmartctlReadOnlyPolicy.buildReadOnlyCommand(executablePath: "/opt/homebrew/bin/smartctl", diskNode: "disk0s1")) == nil, "Rejects partition disk0s1")
        expect((try? SmartctlReadOnlyPolicy.buildReadOnlyCommand(executablePath: "/opt/homebrew/bin/smartctl", diskNode: "/dev/rdisk0")) == nil, "Rejects raw character device /dev/rdisk0")
        expect((try? SmartctlReadOnlyPolicy.buildReadOnlyCommand(executablePath: "/usr/bin/dd", diskNode: "disk0")) == nil, "Rejects non-smartctl binary")
        expect((try? SmartctlReadOnlyPolicy.verifyArgumentsAreStrictlyReadOnly(["-t", "short", "/dev/disk0"])) == nil, "Blocks SMART self-test (-t) write trigger")
        expect((try? SmartctlReadOnlyPolicy.verifyArgumentsAreStrictlyReadOnly(["-s", "on", "/dev/disk0"])) == nil, "Blocks SMART state mutation (-s)")
    }

    private static func testSmartctlJSONAndPlainTextParsing() {
        print("\n-- Gate 2: smartmontools JSON & Plain-Text Decoding --")
        let sampleJSON = """
        {
          "device": { "name": "/dev/disk0", "type": "nvme", "protocol": "NVMe" },
          "model_name": "APPLE SSD AP0512Z",
          "serial_number": "C02XYZ123456",
          "firmware_version": "873.100",
          "user_capacity": { "bytes": 500277792768 },
          "smart_status": { "passed": true },
          "nvme_smart_health_information_log": {
            "critical_warning": 0,
            "temperature": 35,
            "available_spare": 100,
            "available_spare_threshold": 99,
            "percentage_used": 3,
            "data_units_read": 95000000,
            "data_units_written": 62500000,
            "host_reads": 1200000000,
            "host_writes": 890000000,
            "power_cycles": 180,
            "power_on_hours": 1450,
            "unsafe_shutdowns": 2,
            "media_errors": 0,
            "num_err_log_entries": 0
          }
        }
        """
        let parsedJSON = SmartctlOutputParser.parse(sampleJSON)
        expect(parsedJSON?.model == "APPLE SSD AP0512Z", "Parses smartctl JSON model")
        expect(parsedJSON?.percentageUsed == 3, "Parses smartctl JSON percentage_used")
        expect(parsedJSON?.totalBytesWritten == 62_500_000 * 512_000, "Converts NVMe data_units_written (x512,000 B) accurately")

        let samplePlainText = """
        Model Number: APPLE SSD AP0256Q
        Serial Number: 0ba019116210ac04
        Firmware Version: 873.40.4
        SMART overall-health self-assessment test result: PASSED
        Critical Warning: 0x00
        Temperature: 38 Celsius
        Available Spare: 100%
        Available Spare Threshold: 99%
        Percentage Used: 7%
        Data Units Read: 281,351,755 [144 TB]
        Data Units Written: 205,078,125 [105 TB]
        Power On Hours: 3,650
        Media and Data Integrity Errors: 0
        """
        let parsedText = SmartctlOutputParser.parse(samplePlainText)
        expect(parsedText?.percentageUsed == 7, "Parses plain-text smartctl Percentage Used")
        expect(parsedText?.availableSpare == 100 && parsedText?.availableSpareThreshold == 99, "Parses plain-text Available Spare & 99% Apple threshold")
        expect(parsedText?.totalBytesWritten == 205_078_125 * 512_000, "Parses comma-formatted plain-text Data Units Written")

        let usbAutoFailJSON = """
        {
          "smartctl": {
            "messages": [{ "string": "/dev/disk4: Unable to detect device type", "severity": "error" }],
            "exit_status": 1
          }
        }
        """
        let usbScsiFailJSON = """
        {
          "smartctl": {
            "messages": [{ "string": "/dev/disk4: Type 'sntrealtek': Not a device of type 'scsi'", "severity": "error" }],
            "exit_status": 1
          }
        }
        """
        expect(SmartctlOutputParser.parse(usbAutoFailJSON, fallbackBSDName: "disk4")?.usbBridgeBlocked == true,
               "Detects macOS USB bridge block ('Unable to detect device type')")
        expect(SmartctlOutputParser.parse(usbScsiFailJSON, fallbackBSDName: "disk4")?.usbBridgeBlocked == true,
               "Detects macOS USB bridge block ('Not a device of type scsi')")
    }

    private static func testLifespanTrajectoryFormulas() {
        print("\n-- Gate 3: SSD Lifespan & Daily Write Projection Formulas --")
        let drive = makeCalibrationDrive()
        let proj = LifespanProjector.project(snapshot: drive)
        let gbPerDay = (proj.lifetimeBytesPerDay ?? 0) / 1_000_000_000.0
        expect(abs(gbPerDay - 287.67) < 1.0, "Computes daily write pace accurately (got \(String(format: "%.2f", gbPerDay)) GB/day)")

        // "7% used" means somewhere in [7%, 8%): the midpoint 7.5% gives 100 / 7.5 x 1 year = 13.33 years total.
        let totalYrs = proj.ratedTotalLifespanYears ?? 0
        expect(abs(totalYrs - 13.33) < 0.05, "Rated horizon uses the 7.5% midpoint: 100 / 7.5 = 13.33 years (got \(String(format: "%.2f", totalYrs)))")
        // Implied rating = 105 TB / 7.5% = 1.4 PB; ceiling = 1.5 x rating = 2.1 PB (above the 2 PB floor).
        expect(approx(Double(proj.impliedRatedTBWBytes ?? 0), 1.4e15, 1e12), "Implied rated endurance = 105 TB / 7.5% = 1.40 PB")
        expect(approx(Double(proj.enduranceCeilingTBWBytes), 2.1e15, 1e12), "Real-world ceiling = 1.5 x rated = 2.10 PB")
        expect(approx(proj.enduranceCeilingRemainingYears, 18.99, 0.05), "Ceiling remaining = (2.1 PB - 105 TB) / (287.67 GB x 365.25) = 18.99 years (got \(String(format: "%.2f", proj.enduranceCeilingRemainingYears)))")
        expect(proj.enduranceCeilingRemainingYears >= (proj.ratedRemainingYears ?? 0), "Ceiling is never shorter than the rated life")
    }

    private static func testHealthScoringAndCompletenessSeparation() {
        print("\n-- Gate 4: 4-Tier Health Scoring & USB Bridge Separation --")
        let healthy = makeCalibrationDrive()
        expect(healthy.overallHealthTier == .ok && healthy.overallHealthRating == 100, "Healthy Apple SSD (100% spare / 99% threshold / 7% wear) scores 100% OK")
        expect(healthy.ssdLifetimeLeftPercent == 93 && healthy.lifetimeLevel == .good, "7% wear reports 93% Rated Endurance Left (GOOD)")

        var degrading = healthy
        degrading.mediaAndIntegrityErrors = 3
        DriveHealthEvaluator.evaluate(snapshot: &degrading)
        expect(degrading.overallHealthTier == .preFail, "Non-zero media integrity errors trigger Pre-Fail tier")

        var failing = healthy
        failing.criticalWarningBits = 0x08
        DriveHealthEvaluator.evaluate(snapshot: &failing)
        expect(failing.overallHealthTier == .failed, "NVMe read-only critical warning bit triggers Failed tier")

        let blockedJSON = """
        {
          "device": { "name": "/dev/disk4", "type": "usb" },
          "smartctl": {
            "messages": [{ "string": "Operation not supported by device" }]
          }
        }
        """
        let blockedSnap = MacSystemTelemetryCollector.snapshotFromPastedSmartctl(blockedJSON)
        expect(blockedSnap?.completeness == .usbBridgeBlocked && blockedSnap?.overallHealthTier == .unknown, "USB SAT block separates TelemetryCompleteness from drive failure")
    }

    private static func testStorageContractBackwardCompatibility() {
        print("\n-- Gate 5: Tolerant History Storage Contract & Serial Redaction --")
        let futureJSON = """
        {
          "schemaVersion": 99,
          "snapshots": [
            {
              "id": "11111111-2222-3333-4444-555555555555",
              "diskIdentity": "APPLE SSD|SER123456",
              "bsdName": "disk0",
              "volumeName": "Macintosh HD",
              "model": "APPLE SSD AP0512Z",
              "serialNumber": "C02SERIAL9876",
              "firmware": "873.1",
              "interconnect": "Apple Fabric",
              "protocolKind": "future_pcie_gen7",
              "isInternal": true,
              "isReferenceProfile": false,
              "capturedAt": "2026-12-06T00:00:00Z",
              "source": "future_collector",
              "completeness": "future_mode",
              "totalCapacityBytes": 500000000000,
              "availableCapacityBytes": 250000000000,
              "bootBytesRead": 1000,
              "bootBytesWritten": 2000,
              "overallHealthTier": "future_tier",
              "overallHealthRating": 98,
              "lifetimeLevel": "future_level",
              "thermalAndSpaceRating": 100,
              "indicators": [],
              "findings": []
            }
          ]
        }
        """.data(using: .utf8)!

        let tmpURL = FileManager.default.temporaryDirectory.appendingPathComponent("pulsedisk-contract-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tmpURL) }
        try? futureJSON.write(to: tmpURL)

        let store = SnapshotHistoryStore(customURL: tmpURL)
        let loaded = store.loadSnapshots()
        expect(loaded.count == 1, "Decodes future/unknown enum cases without dropping snapshot history")
        expect(loaded.first?.overallHealthTier == .unknown && loaded.first?.protocolKind == .virtualOrUnknown, "Maps unknown stored enum strings safely to .unknown")
        expect(loaded.first?.redactedSerial(hideSerial: true) == "••••••••9876", "Redacts hardware serial number leaving only last 4 chars")
    }

    private static func testLiveReadOnlySystemTelemetry() {
        print("\n-- Gate 6: Live Read-Only macOS System Telemetry & Embedded smartctl --")
        let install = SmartctlReadOnlyPolicy.locateSmartctlInstallation()
        expect(install?.isEmbeddedInApp == true, "Resolves embedded smartctl 7.5 binary automatically without Homebrew")
        expect(install?.drivedbPath != nil, "Resolves embedded drivedb.h database automatically")
        if let inst = install, let db = inst.drivedbPath {
            let cmd = try? SmartctlReadOnlyPolicy.buildReadOnlyCommand(
                executablePath: inst.executablePath,
                diskNode: "disk0",
                bridge: .nvme,
                drivedbPath: db
            )
            expect(cmd?.arguments.contains("-B") == true, "Passes verified embedded -B drivedb.h flag cleanly")
        }

        let bundle = MacSystemTelemetryCollector.collectAllReadOnly()
        if isCI && bundle.drives.isEmpty {
            skip("Enumerates live internal Mac drive")
        } else {
            expect(!bundle.drives.isEmpty, "Enumerates live internal Mac drive")
        }
        expect(!bundle.runtime.chipBrand.isEmpty, "Detects Apple Silicon SoC (\(bundle.runtime.chipBrand), \(bundle.runtime.cpuCoreCount) cores)")
        expect(bundle.runtime.isArm64Native && !bundle.runtime.isRosettaTranslated, "Verifies native arm64 execution")
        expect(bundle.runtime.uptimeSeconds > 0, "Reads Darwin sysctl kern.boottime uptime (\(bundle.runtime.formattedUptime))")

        let simulatedForceInstall = SystemRuntimeSummary(
            bootDate: Date(),
            uptimeSeconds: 3600,
            physicalRAMBytes: 16_000_000_000,
            swapTotalBytes: 0,
            swapUsedBytes: 0,
            swapFreeBytes: 0,
            swapEncrypted: true,
            sumProcessBytesWritten: 0,
            sumProcessBytesRead: 0,
            smartctlPath: install?.executablePath,
            drivedbPath: install?.drivedbPath,
            isEmbeddedSmartctl: true,
            chipBrand: "Intel(R) Core(TM)",
            cpuCoreCount: 8,
            macOSVersion: "15.0",
            isArm64Native: false,
            isRosettaTranslated: true,
            bundlePath: "/private/var/folders/xx/AppTranslocation/PulseDisk.app",
            isAppTranslocated: true,
            isInstalledInApplications: false
        )
        let advisories = simulatedForceInstall.installationAdvisories
        expect(advisories.count == 2 && advisories.allSatisfy(\.isWarning), "Generates Rosetta/non-M-series and Gatekeeper AppTranslocation advisories")

        if let first = bundle.drives.first {
            let proj = LifespanProjector.project(snapshot: first, runtime: bundle.runtime)
            let md = DiagnosticReportFormatter.makeMarkdownReport(
                snapshot: first,
                projection: proj,
                runtime: bundle.runtime,
                topWriters: bundle.topWriters,
                redactSerial: true
            )
            expect(md.contains("PulseDisk v\(PulseDiskVersion.current)"), "Generates redacted Markdown diagnostic report with current version")
        }
    }

    private static func testSpeedBenchmarkSafetyAndMatrix() {
        print("\n-- Gate 7: Disk Speed Benchmark Safety & Workload Matrix --")
        expect((try? DiskSpeedBenchmarkService.validateTargetDirectory(URL(fileURLWithPath: "/dev"))) == nil, "Rejects /dev as benchmark target")
        expect((try? DiskSpeedBenchmarkService.validateTargetDirectory(URL(fileURLWithPath: "/System/Library"))) == nil, "Rejects /System as benchmark target")

        let wearStr = BenchmarkStressSize.standard1GB.wearImpactPercentText(ratedTBWBytes: 300_000_000_000_000)
        expect(wearStr == "< 0.001% of rated TBW", "Computes transparent wear impact preview (\(wearStr))")

        let sampleRes = DiskSpeedBenchmarkResult(
            targetVolumeName: "Macintosh HD",
            stressSizeMB: 1024,
            sequentialWriteMBps: 4680,
            sequentialReadMBps: 5420,
            random4KWriteMBps: 310,
            random4KReadMBps: 88,
            startTempCelsius: 35,
            endTempCelsius: 38
        )
        expect(sampleRes.workloadReadiness.allSatisfy(\.passed), "Fast Apple Silicon NVMe passes all 4 pro workload readiness checks")
    }

    // MARK: - Gate 8: ATA unit conversions (vendor attribute names from drivedb.h)

    private static func ataJSON(_ rows: [(id: Int, name: String, value: Int, thresh: Int, raw: UInt64, whenFailed: String)], blockSize: Int? = nil, devStats: [(String, UInt64)] = []) -> String {
        let table = rows.map { r in
            "{\"id\":\(r.id),\"name\":\"\(r.name)\",\"value\":\(r.value),\"worst\":\(r.value),\"thresh\":\(r.thresh),\"when_failed\":\"\(r.whenFailed)\",\"raw\":{\"value\":\(r.raw)}}"
        }.joined(separator: ",")
        let lbs = blockSize.map { ",\"logical_block_size\":\($0)" } ?? ""
        let ds = devStats.isEmpty ? "" : ",\"ata_device_statistics\":{\"pages\":[{\"number\":1,\"table\":[" + devStats.map { "{\"name\":\"\($0.0)\",\"value\":\($0.1)}" }.joined(separator: ",") + "]}]}"
        return "{\"device\":{\"name\":\"/dev/disk4\",\"type\":\"sat\",\"protocol\":\"ATA\"},\"model_name\":\"TEST SATA SSD\",\"serial_number\":\"S1\",\"smart_status\":{\"passed\":true}\(lbs)\(ds),\"ata_smart_attributes\":{\"table\":[\(table)]}}"
    }

    private static func testATAUnitConversions() {
        print("\n-- Gate 8: SATA Write Counter Units (32 MiB / GiB / GB / LBA) --")
        let intel = SmartctlOutputParser.parse(ataJSON([(241, "Host_Writes_32MiB", 100, 0, 1_000_000, "")]))
        expect(intel?.totalBytesWritten == 1_000_000 * 33_554_432, "Intel Host_Writes_32MiB: 1,000,000 units = 33.55 TB (was 512 MB)")

        let wd = SmartctlOutputParser.parse(ataJSON([(241, "Total_Writes_GiB", 100, 0, 10_000, "")]))
        expect(wd?.totalBytesWritten == 10_000 * 1_073_741_824, "WD Total_Writes_GiB uses binary GiB (2^30), not 10^9")

        let kingston = SmartctlOutputParser.parse(ataJSON([(241, "Lifetime_Wts_Frm_Hst_GB", 100, 0, 5_000, "")]))
        expect(kingston?.totalBytesWritten == 5_000 * 1_000_000_000, "Decimal *_GB counters use 10^9")

        let samsung512 = SmartctlOutputParser.parse(ataJSON([(241, "Total_LBAs_Written", 99, 0, 2_000_000_000, "")]))
        expect(samsung512?.totalBytesWritten == 2_000_000_000 * 512, "Total_LBAs_Written defaults to 512-byte sectors")
        let samsung4k = SmartctlOutputParser.parse(ataJSON([(241, "Total_LBAs_Written", 99, 0, 2_000_000_000, "")], blockSize: 4096))
        expect(samsung4k?.totalBytesWritten == 2_000_000_000 * 4096, "Total_LBAs_Written honours a 4096-byte logical sector size")

        let nand = SmartctlOutputParser.parse(ataJSON([(241, "Sectors_Written_to_NAND", 100, 0, 9_999, "")]))
        expect(nand?.totalBytesWritten == nil, "NAND-side counters are not mistaken for host writes")

        let crucial = SmartctlOutputParser.parse(ataJSON([
            (202, "Percent_Lifetime_Remain", 97, 1, 3, ""),
            (246, "Total_LBAs_Written", 100, 0, 80_000_000_000, "")
        ]))
        expect(crucial?.percentageUsed == 3, "Crucial #202 Percent_Lifetime_Remain 97 -> 3% used")
        expect(crucial?.totalBytesWritten == 80_000_000_000 * 512, "Crucial #246 Total_LBAs_Written is read")

        let devstat = SmartctlOutputParser.parse(ataJSON(
            [(241, "Total_LBAs_Written", 99, 0, 1, ""), (177, "Wear_Leveling_Count", 90, 0, 50, "")],
            devStats: [("Logical Sectors Written", 4_374_373_928), ("Percentage Used Endurance Indicator", 4)]
        ))
        expect(devstat?.totalBytesWritten == 4_374_373_928 * 512, "ATA Device Statistics 'Logical Sectors Written' wins over vendor attributes")
        expect(devstat?.percentageUsed == 4, "Device Statistics endurance indicator wins over #177")

        let samsungWear = SmartctlOutputParser.parse(ataJSON([(177, "Wear_Leveling_Count", 92, 0, 120, "")]))
        expect(samsungWear?.percentageUsed == 8, "Samsung #177 Wear_Leveling_Count 92 -> 8% used")

        let plain = """
        Device Model:     INTEL SSDSC2BB480G4
        Serial Number:    BTWL123
        Sector Sizes:     512 bytes logical, 4096 bytes physical
        SMART overall-health self-assessment test result: PASSED
        ID# ATTRIBUTE_NAME          FLAG     VALUE WORST THRESH TYPE      UPDATED  WHEN_FAILED RAW_VALUE
          5 Reallocated_Sector_Ct   0x0032   100   100   000    Old_age   Always       -       0
        194 Temperature_Celsius     0x0022   072   072   000    Old_age   Always       -       28 (Min/Max 20/45)
        233 Media_Wearout_Indicator 0x0032   095   095   000    Old_age   Always       -       0
        241 Host_Writes_32MiB       0x0032   100   100   000    Old_age   Always       -       123,456
        """
        let pt = SmartctlOutputParser.parse(plain)
        expect(pt?.protocolKind == .ata, "Plain-text SATA report is recognised as ATA")
        expect(pt?.totalBytesWritten == 123_456 * 33_554_432, "Plain-text attribute table: Host_Writes_32MiB converted correctly")
        expect(pt?.percentageUsed == 5 && pt?.temperatureCelsius == 28 && pt?.reallocatedSectors == 0, "Plain-text #233 wear, #194 temperature and #5 parsed")
    }

    // MARK: - Gate 9: Failure predictors and overflow safety

    private static func testFailurePredictorsAndOverflow() {
        print("\n-- Gate 9: SATA Failure Predictors & Overflow Safety --")
        let parsed = SmartctlOutputParser.parse(ataJSON([
            (187, "Reported_Uncorrect", 100, 0, 2, ""),
            (197, "Current_Pending_Sector", 100, 0, 1, ""),
            (198, "Offline_Uncorrectable", 100, 0, 0, ""),
            (5, "Reallocated_Sector_Ct", 5, 10, 300, "now")
        ]))
        expect(parsed?.reportedUncorrectable == 2 && parsed?.pendingSectors == 1 && parsed?.offlineUncorrectable == 0, "Parses #187, #197, #198")
        expect(parsed?.failingAttributes == ["Reallocated_Sector_Ct"], "Detects an attribute FAILING_NOW (value 5 <= threshold 10)")

        if let p = parsed {
            var snap = DriveSnapshot(
                diskIdentity: "sata-test", bsdName: "disk4", volumeName: "T", model: p.model, serialNumber: "S1",
                firmware: "", interconnect: "USB", protocolKind: .ata, isInternal: false, source: .smartctlJSON,
                completeness: .fullSMART, totalCapacityBytes: 480_000_000_000, availableCapacityBytes: 200_000_000_000,
                smartOverallPassed: true, reallocatedSectors: p.reallocatedSectors,
                reportedUncorrectable: p.reportedUncorrectable, pendingSectors: p.pendingSectors,
                offlineUncorrectable: p.offlineUncorrectable,
                failingAttributes: p.failingAttributes, freeSpaceKnown: true, volumeCapacityBytes: 480_000_000_000
            )
            DriveHealthEvaluator.evaluate(snapshot: &snap)
            expect(snap.overallHealthTier == .failed && snap.overallHealthRating <= 29, "A threshold failure makes the drive Failed with a score of 29 or less")
            expect(snap.findings.contains { $0.id == "pending_sectors" }, "Pending sectors produce a finding with a reason")
        }

        let hugeNVMe = """
        {"device":{"name":"/dev/disk0","protocol":"NVMe"},"model_name":"X",
         "nvme_smart_health_information_log":{"critical_warning":0,"percentage_used":1,"data_units_written":40000000000000}}
        """
        let huge = SmartctlOutputParser.parse(hugeNVMe)
        expect(huge != nil && huge?.totalBytesWritten == nil, "Overflowing data_units_written is dropped instead of crashing")
        let hugeText = SmartctlOutputParser.parse("Model Number: X\nData Units Written: 99,999,999,999,999,999,999 [?]")
        expect(hugeText?.totalBytesWritten == nil, "Overflowing pasted value is dropped instead of crashing")
        expect(SmartctlUnits.multiply(UInt64.max / 2, 3) == nil && SmartctlUnits.multiply(4, 5) == 20, "Overflow-safe multiply")
    }

    // MARK: - Gate 10: Health rules

    private static func evaluated(_ mutate: (inout DriveSnapshot) -> Void) -> DriveSnapshot {
        var snap = makeCalibrationDrive()
        mutate(&snap)
        DriveHealthEvaluator.evaluate(snapshot: &snap)
        return snap
    }

    private static func testHealthRuleCalibration() {
        print("\n-- Gate 10: Health Rules (critical bits, spare, heat, score/verdict agreement) --")
        let hot = evaluated { $0.criticalWarningBits = 0x02 }
        expect(hot.overallHealthTier == .warning, "Temperature critical bit (0x02) is a warning, not Failed")
        expect(hot.overallHealthRating <= 89, "Warning drives never show a score above 89 (got \(hot.overallHealthRating))")

        let spareBelow = evaluated { $0.criticalWarningBits = 0x01 }
        expect(spareBelow.overallHealthTier == .preFail, "Spare-below-threshold bit (0x01) is Pre-fail")
        let readOnly = evaluated { $0.criticalWarningBits = 0x08 }
        expect(readOnly.overallHealthTier == .failed && readOnly.overallHealthRating <= 29, "Read-only bit (0x08) is Failed, score 29 or less")

        expect(DriveHealthEvaluator.spareSeverity(spare: 100, threshold: 99) == .ok, "Apple 100% spare / 99% threshold is OK")
        expect(DriveHealthEvaluator.spareSeverity(spare: 98, threshold: 99) == .warning, "Apple 98% spare is a warning, not Failed")
        expect(DriveHealthEvaluator.spareSeverity(spare: 70, threshold: 99) == .preFail, "Apple 70% spare is Pre-fail")
        expect(DriveHealthEvaluator.spareSeverity(spare: 40, threshold: 99) == .failed, "Apple 40% spare is Failed")
        expect(DriveHealthEvaluator.spareSeverity(spare: 9, threshold: 10) == .failed, "Standard 9% spare under 10% threshold is Failed")
        expect(DriveHealthEvaluator.spareSeverity(spare: 14, threshold: 10) == .preFail, "Standard 14% spare (within 5 of threshold) is Pre-fail")
        expect(DriveHealthEvaluator.spareSeverity(spare: 25, threshold: 10) == .warning, "Standard 25% spare is a warning")
        expect(DriveHealthEvaluator.spareSeverity(spare: 60, threshold: 10) == .ok, "Standard 60% spare is OK")
        let lowSpare = evaluated { $0.availableSparePercent = 70 }
        expect(lowSpare.findings.contains { $0.id == "available-spare" }, "Every non-OK spare level explains itself with a finding")

        let veryHot = evaluated { $0.temperatureCelsius = 82 }
        expect(veryHot.overallHealthTier == .warning, "82 °C is a warning (heat throttles; it is not a failure sign)")

        let media = evaluated { $0.mediaAndIntegrityErrors = 12 }
        expect(media.overallHealthTier == .failed, "10+ media errors are Failed")
    }

    // MARK: - Gate 11: Free space is never invented

    private static func testFreeSpaceHonesty() {
        print("\n-- Gate 11: Free Space Honesty --")
        let unmounted = evaluated {
            $0.freeSpaceKnown = false
            $0.availableCapacityBytes = 0
        }
        expect(!unmounted.hasKnownFreeSpace, "Unmounted drive reports free space as unknown")
        expect(!unmounted.findings.contains { $0.id == "low-free-space" }, "Unknown free space never triggers a low-space warning")
        expect(unmounted.overallHealthTier == .ok, "Unknown free space does not change the health verdict")

        let tight = evaluated {
            $0.freeSpaceKnown = true
            $0.volumeCapacityBytes = 200_000_000_000
            $0.availableCapacityBytes = 10_000_000_000 // 5% of the volume
        }
        expect(approx(tight.freeSpacePercent, 5.0, 0.001), "Free % is measured against the volume size (10 GB of 200 GB = 5%)")
        expect(tight.findings.contains { $0.id == "low-free-space" } && tight.overallHealthTier == .warning, "5% free is a warning with a finding")
        expect(tight.overallHealthRating <= 89, "Low free space lowers the score to match the warning")

        let pasted = MacSystemTelemetryCollector.snapshotFromPastedSmartctl("""
        Model Number: SAMSUNG MZVL21T0
        SMART overall-health self-assessment test result: PASSED
        Percentage Used: 2%
        """)
        expect(pasted?.hasKnownFreeSpace == false && pasted?.totalCapacityBytes == 0, "Pasted reports get no invented capacity or free space")
    }

    // MARK: - Gate 12: Lifespan accuracy

    private static func testLifespanAccuracy() {
        print("\n-- Gate 12: Lifespan Accuracy (coarse % used, snapshot windows, Mac age) --")
        let now = Date()
        var mac = makeCalibrationDrive()
        mac.referenceDaysActive = nil
        mac.percentageUsed = 1
        mac.totalBytesWritten = 39_600_000_000_000
        mac.totalCapacityBytes = 500_000_000_000
        mac.powerOnHours = 1_348
        mac.capturedAt = now

        let setup400 = SystemRuntimeSummary(
            bootDate: now.addingTimeInterval(-4.5 * 86_400), uptimeSeconds: 4.5 * 86_400, physicalRAMBytes: 18_000_000_000,
            swapTotalBytes: 0, swapUsedBytes: 0, swapFreeBytes: 0, swapEncrypted: true,
            sumProcessBytesWritten: 0, sumProcessBytesRead: 0, smartctlPath: nil,
            macSetupDate: now.addingTimeInterval(-400 * 86_400)
        )
        let p = LifespanProjector.project(snapshot: mac, runtime: setup400, now: now)
        expect(approx(p.activeDays, 400, 0.01), "Internal SSD age uses the Mac's setup date (400 days), not power-on hours / 9.5")
        expect(approx(p.effectiveBytesPerDay, 39.6e12 / 400, 1e6), "Lifetime rate = 39.6 TB / 400 days = 99 GB a day")
        expect(approx(Double(p.impliedRatedTBWBytes ?? 0), 39.6e12 / 0.015, 1e9), "1% used -> rating = 39.6 TB / 1.5% = 2.64 PB (midpoint)")
        expect(p.ratedEstimateIsRough, "1% used is flagged as a rough estimate")
        expect(p.enduranceCeilingRemainingYears >= (p.ratedRemainingYears ?? 0), "Ceiling >= rated life (was 31 yrs vs 50+ yrs before)")

        // Short snapshot window (10 h) must NOT drive the estimate; a 4-day window must.
        var old10h = mac
        old10h.capturedAt = now.addingTimeInterval(-10 * 3600)
        old10h.totalBytesWritten = 39_600_000_000_000 - 72_000_000_000 // 72 GB in 10 h (a busy afternoon)
        let shortWin = LifespanProjector.project(snapshot: mac, historyForDisk: [old10h], runtime: setup400, now: now)
        expect(approx(shortWin.snapshotWindowHours, 10, 0.01) && approx(shortWin.effectiveBytesPerDay, 39.6e12 / 400, 1e6),
               "A 10-hour snapshot window is shown but not used (would have scaled to 173 GB a day)")

        var old4d = mac
        old4d.capturedAt = now.addingTimeInterval(-4 * 86_400)
        old4d.totalBytesWritten = 39_600_000_000_000 - 240_000_000_000 // 240 GB in 4 days
        let longWin = LifespanProjector.project(snapshot: mac, historyForDisk: [old4d], runtime: setup400, now: now)
        expect(approx(longWin.effectiveBytesPerDay, 60e9, 1e6), "A 4-day snapshot window is used: 240 GB / 4 days = 60 GB a day")

        // No calendar anchor + short uptime: estimated lifetime beats a 12-hour boot window.
        var ext = mac
        ext.isInternal = false
        ext.bootBytesWritten = 50_000_000_000
        let shortBoot = SystemRuntimeSummary(
            bootDate: now.addingTimeInterval(-12 * 3600), uptimeSeconds: 12 * 3600, physicalRAMBytes: 18_000_000_000,
            swapTotalBytes: 0, swapUsedBytes: 0, swapFreeBytes: 0, swapEncrypted: true,
            sumProcessBytesWritten: 0, sumProcessBytesRead: 0, smartctlPath: nil
        )
        let pe = LifespanProjector.project(snapshot: ext, runtime: shortBoot, now: now)
        expect(approx(pe.activeDays, 1_348 / 9.5, 0.01) && pe.effectiveBasisLabel.contains("lifetime"),
               "Without a setup date, a 12-hour restart window is not trusted over the lifetime average")

        // Reinstalled Mac: setup 14 days ago, but the SSD has 1,349 power-on hours (56 days awake).
        var reinstalled = mac
        reinstalled.powerOnHours = 1_349
        reinstalled.bootBytesWritten = 180_000_000_000 // 180 GB in 4.5 days since boot
        let setup14 = SystemRuntimeSummary(
            bootDate: now.addingTimeInterval(-4.5 * 86_400), uptimeSeconds: 4.5 * 86_400, physicalRAMBytes: 18_000_000_000,
            swapTotalBytes: 0, swapUsedBytes: 0, swapFreeBytes: 0, swapEncrypted: true,
            sumProcessBytesWritten: 0, sumProcessBytesRead: 0, smartctlPath: nil,
            macSetupDate: now.addingTimeInterval(-14 * 86_400)
        )
        let pr = LifespanProjector.project(snapshot: reinstalled, runtime: setup14, now: now)
        expect(approx(pr.effectiveBytesPerDay, 40e9, 1e6) && pr.effectiveBasisLabel.contains("restart"),
               "Reinstalled Mac: uses the measured since-restart pace (180 GB / 4.5 days = 40 GB a day), not 39.6 TB / 56 days = 707 GB a day")
        expect(pr.activeDaysSourceLabel.contains("at least"), "Reinstalled Mac: age is shown as a lower bound")

        var fresh = mac
        fresh.percentageUsed = 0
        fresh.totalBytesWritten = 4_340_000_000_000
        fresh.totalCapacityBytes = 4_000_000_000_000
        let pf = LifespanProjector.project(snapshot: fresh, runtime: setup400, now: now)
        expect((pf.impliedRatedTBWBytes ?? 0) >= 2_400_000_000_000_000 && (pf.impliedRatedTBWBytes ?? 0) >= 434_000_000_000_000,
               "0% used -> rating is at least max(industry 2.4 PB, 100x written)")
    }

    // MARK: - Gate 13: Live volume mapping on this Mac

    private static func testLiveVolumeMapping() {
        print("\n-- Gate 13: Live Volume -> Physical Disk Mapping --")
        if isCI {
            skip("Live volume -> physical SSD mapping, free space and lifespan on real hardware")
            return
        }
        guard let rootDisk = MacSystemTelemetryCollector.physicalWholeDisk(forPath: "/") else {
            expect(false, "Maps / to a physical disk")
            return
        }
        expect(rootDisk.hasPrefix("disk"), "Maps / (APFS volume) to physical disk \(rootDisk)")
        let bundle = MacSystemTelemetryCollector.collectAllReadOnly()
        let boot = bundle.drives.first { $0.bsdName == rootDisk }
        expect(boot != nil, "The boot SSD (\(rootDisk)) is in the drive list")
        expect(boot?.hasKnownFreeSpace == true && (boot?.freeSpacePercent ?? -1) > 0 && (boot?.freeSpacePercent ?? 101) < 100,
               "Boot SSD free space is real: \(String(format: "%.1f", boot?.freeSpacePercent ?? -1))% of \(StorageFormatter.bytes(boot?.volumeCapacityBytes ?? 0))")
        let names = bundle.drives.map(\.volumeName)
        expect(names.filter { $0 == boot?.volumeName }.count == 1, "No phantom second '\(boot?.volumeName ?? "?")' drive (disk images and SD cards excluded)")
        for d in bundle.drives {
            print("     \(d.bsdName)  \(d.isInternal ? "internal" : "external")  \(d.volumeName)  \(d.model)  free:\(d.hasKnownFreeSpace ? String(format: "%.1f%%", d.freeSpacePercent) : "n/a")  written:\(d.totalBytesWritten.map { StorageFormatter.bytes($0) } ?? "n/a")  used:\(d.percentageUsed.map { "\($0)%" } ?? "n/a")  tier:\(d.overallHealthTier.rawValue) \(d.overallHealthRating)")
        }
        if let b = boot {
            let p = LifespanProjector.project(snapshot: b, runtime: bundle.runtime)
            print("     lifespan: age \(Int(p.activeDays)) d (\(p.activeDaysSourceLabel)); rate \(StorageFormatter.gbPerDay(fromBytesPerDay: p.effectiveBytesPerDay)) (\(p.effectiveBasisLabel)); rated \(StorageFormatter.years(p.ratedRemainingYears ?? p.industryRemainingYears)); ceiling \(StorageFormatter.years(p.enduranceCeilingRemainingYears))")
            expect(p.enduranceCeilingRemainingYears >= (p.ratedRemainingYears ?? 0), "Live: ceiling >= rated life")
            let ageDF = DateFormatter(); ageDF.dateFormat = "yyyy-MM-dd"
            let cands = MacSystemTelemetryCollector.macSetupDateCandidates()
            for c in cands { print("     setup-date source \(c.source): \(ageDF.string(from: c.date))") }
            print("     power-on hours: \(b.powerOnHours.map(String.init) ?? "n/a")")
            if let earliest = cands.map({ $0.date }).min() {
                expect(bundle.runtime.macSetupDate == earliest, "Mac age uses the earliest setup record (survives macOS upgrades)")
            }
        }
    }

    // MARK: - Gate 14: Real 256 MB speed test (opt-in: PULSEDISK_SELFTEST_BENCH=1)

    private static func testLiveSpeedBenchmarkIfRequested() {
        guard ProcessInfo.processInfo.environment["PULSEDISK_SELFTEST_BENCH"] == "1" else { return }
        print("\n-- Gate 14: Live 256 MB Speed Test --")
        do {
            let res = try DiskSpeedBenchmarkService.runBenchmark(
                stressSize: .quick256MB,
                shouldCancel: { false },
                onProgress: { _ in }
            )
            print(String(format: "     %@: write %.0f MB/s · read %.0f MB/s · 4K write %.1f · 4K read %.1f MB/s",
                         res.targetVolumeName, res.sequentialWriteMBps, res.sequentialReadMBps, res.random4KWriteMBps, res.random4KReadMBps))
            expect(res.sequentialWriteMBps > 50 && res.sequentialReadMBps > 50, "Sequential results are real numbers")
            expect(res.random4KReadMBps > 1 && res.random4KWriteMBps > 1, "4K results are real numbers (every I/O checked)")
            let leftovers = (try? FileManager.default.contentsOfDirectory(atPath: DiskSpeedBenchmarkService.defaultCacheDirectory().path)) ?? []
            expect(!leftovers.contains { $0.hasPrefix("pulsedisk-bench-") }, "Temporary benchmark file was deleted")
        } catch {
            expect(false, "Speed test ran: \(error.localizedDescription)")
        }
    }

    // MARK: - Gate 15: S.M.A.R.T. Health Accuracy, Breakdown & Dual-Source Verification

    private static func testHealthAccuracyAndDualSourceVerification() {
        print("\n-- Gate 15: S.M.A.R.T. Health Accuracy, Breakdown & Dual-Source Verification --")

        let w49 = evaluated { $0.percentageUsed = 49 }
        let w50 = evaluated { $0.percentageUsed = 50 }
        let w65 = evaluated { $0.percentageUsed = 65 }
        let w79 = evaluated { $0.percentageUsed = 79 }
        let w80 = evaluated { $0.percentageUsed = 80 }
        let w105 = evaluated { $0.percentageUsed = 105 }

        expect(w49.overallHealthRating == 100 && w49.overallHealthTier == .ok, "49% wear stays 100/100 OK")
        expect(w50.overallHealthRating == 99 && w50.overallHealthTier == .ok, "50% wear begins smooth gradual scoring (99/100 OK)")
        expect(w65.overallHealthRating < w50.overallHealthRating && w65.overallHealthRating > w79.overallHealthRating, "65% wear scores smoothly between 50% and 79% (got \(w65.overallHealthRating))")
        expect(w79.overallHealthRating == 90 && w79.overallHealthTier == .ok, "79% wear reaches 90/100 smoothly right before 80% warning")
        expect(w80.overallHealthRating == 85 && w80.overallHealthTier == .warning, "80% wear transitions cleanly to Warning (85/100)")
        let pastRatedIndicator = w105.indicators.first { $0.id == "percentage_used" }
        expect(w105.ssdLifetimeLeftPercent == 0 && (pastRatedIndicator?.formattedValue.contains("5% past rated TBW") == true),
               "105% wear clamps life left to 0% and reports '5% past rated TBW'")

        // Mathematical invariance: 100 - sum(breakdown deductions) == overallHealthRating across all tiers
        let cases: [(String, DriveSnapshot)] = [
            ("healthy", w49),
            ("moderate-wear", w65),
            ("warm-warning-capped", evaluated { $0.temperatureCelsius = 70 }),
            ("prefail-capped", evaluated { $0.mediaAndIntegrityErrors = 2 }),
            ("failed-capped", evaluated { $0.criticalWarningBits = 0x08 })
        ]
        for (label, snap) in cases {
            let items = snap.healthBreakdown ?? []
            let totalDed = items.reduce(0) { $0 + $1.deduction }
            let computed = max(0, 100 - totalDed)
            expect(!items.isEmpty && computed == snap.overallHealthRating,
                   "Health breakdown sums exactly to rating for \(label) (100 - \(totalDed) = \(computed) == \(snap.overallHealthRating))")
        }

        // Dual-source verification (Apple IOKit vs smartctl)
        let smartJSON = """
        {
          "device": { "name": "/dev/disk0", "type": "nvme", "protocol": "NVMe" },
          "model_name": "APPLE SSD AP0512Z",
          "serial_number": "SER",
          "firmware_version": "873",
          "user_capacity": { "bytes": 500000000000 },
          "smart_status": { "passed": true },
          "nvme_smart_health_information_log": {
            "critical_warning": 0,
            "temperature": 36,
            "available_spare": 100,
            "available_spare_threshold": 99,
            "percentage_used": 2,
            "data_units_written": 78125000,
            "media_errors": 0
          }
        }
        """
        guard let smartReport = SmartctlOutputParser.parse(smartJSON) else {
            expect(false, "Dual-source test JSON parsed")
            return
        }

        let agree = MacSystemTelemetryCollector.crossCheckDualSources(
            iokitPercentageUsed: 2,
            iokitAvailableSpare: 100,
            iokitMediaErrors: 0,
            iokitCriticalWarning: 0,
            iokitTemperatureCelsius: 38, // +2 °C live drift allowed
            iokitBytesWritten: 40_002_000_000_000, // +2 GB live drift allowed
            smartctl: smartReport
        )
        expect(agree.status == .verified && agree.detail == nil, "Dual-source cross-check verifies agreeing IOKit & smartctl readings (tolerating minor live drift)")

        let disagree = MacSystemTelemetryCollector.crossCheckDualSources(
            iokitPercentageUsed: 8,
            iokitAvailableSpare: 100,
            iokitMediaErrors: 3,
            iokitCriticalWarning: 0,
            iokitTemperatureCelsius: 36,
            iokitBytesWritten: 40_000_000_000_000,
            smartctl: smartReport
        )
        expect(disagree.status == .mismatch && (disagree.detail?.contains("wear %") == true) && (disagree.detail?.contains("media errors") == true),
               "Dual-source cross-check flags diverging wear % or media errors transparently")
    }

    // MARK: - Gate 16: TBW Expectations, Catalog Lookup, DWPD & Custom TBW

    private static func testTBWExpectationsCatalogAndDWPD() {
        print("\n-- Gate 16: TBW Expectations, Catalog Lookup, DWPD & Custom TBW --")

        let sam2TB = KnownSSDTBWCatalog.lookup(model: "Samsung SSD 990 PRO 2TB", capacityBytes: 2_000_398_934_016)
        expect(sam2TB?.ratedTBWBytes == 1_200_000_000_000_000, "Catalog resolves Samsung 990 PRO 2 TB -> 1,200 TBW")

        let wd1TB = KnownSSDTBWCatalog.lookup(model: "WD_BLACK SN850X 1000GB", capacityBytes: 1_000_204_886_016)
        expect(wd1TB?.ratedTBWBytes == 600_000_000_000_000, "Catalog resolves WD_BLACK SN850X 1 TB -> 600 TBW")

        let p3Plus2TB = KnownSSDTBWCatalog.lookup(model: "CT2000P3PSSD8 Crucial P3 Plus", capacityBytes: 2_000_398_934_016)
        expect(p3Plus2TB?.ratedTBWBytes == 440_000_000_000_000, "Catalog resolves Crucial P3 Plus 2 TB (QLC) -> 440 TBW")

        let kc1TB = KnownSSDTBWCatalog.lookup(model: "KINGSTON SKC3000S1024G KC3000", capacityBytes: 1_024_209_543_168)
        expect(kc1TB?.ratedTBWBytes == 800_000_000_000_000, "Catalog resolves Kingston KC3000 1 TB -> 800 TBW")

        let apple = KnownSSDTBWCatalog.lookup(model: "APPLE SSD AP0512Z", capacityBytes: 500_277_792_768)
        expect(apple == nil, "Catalog intentionally returns nil for Apple SSDs (no official published TBW)")

        let now = Date()
        var mac500 = makeCalibrationDrive()
        mac500.model = "APPLE SSD AP0512Z"
        mac500.referenceDaysActive = 500.0
        mac500.totalCapacityBytes = 500_000_000_000
        mac500.percentageUsed = 1
        mac500.totalBytesWritten = 40_000_000_000_000 // 40 TB -> 80 GB/day
        mac500.totalBytesRead = 120_000_000_000_000   // 120 TB -> 3.0:1 R/W
        mac500.capturedAt = now

        let proj = LifespanProjector.project(snapshot: mac500, now: now)
        expect(proj.expectedTBWBytes == 300_000_000_000_000, "500 GB Apple SSD (<5% rough wear) uses 300 TBW TLC class baseline")
        expect(proj.remainingTBWBytes == 260_000_000_000_000, "Remaining TBW budget = 300 TB - 40 TB = 260 TB")
        expect(approx(proj.tbwConsumedPercent, 13.33, 0.05), "TBW consumed = 40 / 300 = 13.3%")
        expect(approx(proj.totalDriveWrites, 80.0, 0.01), "Total drive writes = 40 TB / 500 GB = 80.0x")
        expect(approx(proj.dwpd, 0.16, 0.005), "DWPD = 80 GB/day / 500 GB = 0.16 DWPD")
        expect(approx(proj.readToWriteRatio, 3.0, 0.01), "Read/Write ratio = 120 TB / 40 TB = 3.0:1")
        expect(proj.writeIntensity == .normal, "80 GB/day classifies as Normal write intensity")

        let lightProj = LifespanProjector.project(snapshot: mac500, customDailyWriteGBOverride: 20, now: now)
        let heavyProj = LifespanProjector.project(snapshot: mac500, customDailyWriteGBOverride: 150, now: now)
        expect(lightProj.writeIntensity == .light && heavyProj.writeIntensity == .heavy, "Write intensity classifies <30 GB/d as Light and >=100 GB/d as Heavy")

        let customProj = LifespanProjector.project(snapshot: mac500, customRatedTBWOverrideTB: 600, now: now)
        expect(customProj.expectedTBWBytes == 600_000_000_000_000 && customProj.remainingTBWBytes == 560_000_000_000_000,
               "Custom Rated TBW override updates expected (600 TBW) & remaining (560 TBW) immediately")

        var retail = mac500
        retail.model = "Samsung SSD 990 PRO 2TB"
        retail.totalCapacityBytes = 2_000_000_000_000
        retail.totalBytesWritten = 120_000_000_000_000
        retail.percentageUsed = 10
        let retailProj = LifespanProjector.project(snapshot: retail, now: now)
        expect(retailProj.expectedTBWBytes == 1_200_000_000_000_000 && retailProj.remainingTBWBytes == 1_080_000_000_000_000 && approx(retailProj.tbwConsumedPercent, 10.0, 0.05),
               "Retail Samsung 990 PRO 2TB automatically uses 1,200 TBW spec (10% consumed, 1,080 TB left)")

        let md = DiagnosticReportFormatter.makeMarkdownReport(snapshot: mac500, projection: proj, runtime: nil, topWriters: [])
        expect(md.contains("Health Score Breakdown") && md.contains("Expected Rated TBW") && md.contains("Remaining TBW Budget") && md.contains("DWPD"),
               "Exported Markdown report includes Health Score Breakdown, Expected TBW, Remaining Budget & DWPD")
    }
}
