import Foundation
import PulseDiskCore

@main
struct PulseDiskSelfTest {
    private static var passed = 0
    private static var failed = 0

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

        print("\n==> Summary: \(passed) passed, \(failed) failed")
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
    }

    private static func testLifespanTrajectoryFormulas() {
        print("\n-- Gate 3: SSD Lifespan & Daily Write Projection Formulas --")
        let drive = makeCalibrationDrive()
        let proj = LifespanProjector.project(snapshot: drive)
        let gbPerDay = (proj.lifetimeBytesPerDay ?? 0) / 1_000_000_000.0
        expect(abs(gbPerDay - 287.67) < 1.0, "Computes daily write pace accurately (got \(String(format: "%.2f", gbPerDay)) GB/day)")

        let totalYrs = proj.ratedTotalLifespanYears ?? 0
        expect(abs(totalYrs - 14.285) < 0.15, "Computes 100 / 7% = 14.29 years rated horizon (got \(String(format: "%.2f", totalYrs)))")
        expect(proj.enduranceCeilingTBWBytes == 2_000_000_000_000_000, "256 GB extended flash horizon defaults to 2 PB (2,000 TB)")
        expect(proj.enduranceCeilingRemainingYears > 17.5 && proj.enduranceCeilingRemainingYears < 18.6, "Computes remaining years to extended 2 PB horizon")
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
        expect(!bundle.drives.isEmpty, "Enumerates live internal Mac drive")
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
}
