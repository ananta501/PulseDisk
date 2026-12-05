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
        print("==> Running PulseDisk Core & Read-Only Safety Suite...")

        testReadOnlySmartctlPolicy()
        testSmartctlJSONAndPlainTextParsing()
        testCreatedTechLifespanTrajectoryMath()
        testDriveDxHealthScoringAndCompletenessSeparation()
        testStorageContractBackwardCompatibility()
        testLiveReadOnlySystemTelemetry()

        print("\n==> Summary: \(passed) passed, \(failed) failed")
        if failed > 0 {
            exit(1)
        }
    }

    // 1. Provable Read-Only Policy Guard
    private static func testReadOnlySmartctlPolicy() {
        print("\n-- Gate 1: Read-Only smartctl Security & Safety Policy --")
        let valid = try? SmartctlReadOnlyPolicy.buildReadOnlyCommand(
            executablePath: "/opt/homebrew/bin/smartctl",
            diskNode: "disk0",
            bridge: .nvme
        )
        expect(valid?.arguments == ["--json=c", "-a", "-d", "nvme", "/dev/disk0"], "Allows whole-disk read-only NVMe query")

        // Reject partitions, rdisk, shell injection, and write/self-test flags
        expect((try? SmartctlReadOnlyPolicy.buildReadOnlyCommand(executablePath: "/opt/homebrew/bin/smartctl", diskNode: "disk0s1")) == nil, "Rejects partition disk0s1")
        expect((try? SmartctlReadOnlyPolicy.buildReadOnlyCommand(executablePath: "/opt/homebrew/bin/smartctl", diskNode: "/dev/rdisk0")) == nil, "Rejects raw character device /dev/rdisk0")
        expect((try? SmartctlReadOnlyPolicy.buildReadOnlyCommand(executablePath: "/usr/bin/dd", diskNode: "disk0")) == nil, "Rejects non-smartctl binary")
        expect((try? SmartctlReadOnlyPolicy.verifyArgumentsAreStrictlyReadOnly(["-t", "short", "/dev/disk0"])) == nil, "Blocks SMART self-test (-t) write trigger")
        expect((try? SmartctlReadOnlyPolicy.verifyArgumentsAreStrictlyReadOnly(["-s", "on", "/dev/disk0"])) == nil, "Blocks SMART state mutation (-s)")
    }

    // 2. smartctl JSON + Plain Text Parsing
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

    // 3. Created Tech Video Trajectory Math Verification (`watch?v=r9MXWjpO7Ao`)
    private static func testCreatedTechLifespanTrajectoryMath() {
        print("\n-- Gate 3: Created Tech Video Lifespan & Daily Write Formulas --")
        let refs = MacSystemTelemetryCollector.makeVideoReferenceProfiles()
        guard let m1Air = refs.first else {
            expect(false, "Missing M1 Air reference profile")
            return
        }
        let proj = LifespanProjector.project(snapshot: m1Air)
        let gbPerDay = (proj.lifetimeBytesPerDay ?? 0) / 1_000_000_000.0
        // Video: 105,000 GB / 365 days = 287.67 GB/day!
        expect(abs(gbPerDay - 287.67) < 1.0, "Matches video's ~287 GB/day calculation (got \(String(format: "%.2f", gbPerDay)))")

        // Video: 100 / 7% = 14.285 years total (13.285 years remaining after 1 year)!
        let totalYrs = proj.ratedTotalLifespanYears ?? 0
        expect(abs(totalYrs - 14.285) < 0.15, "Matches video's 100 / 7% = 14.2 years total lifespan (got \(String(format: "%.2f", totalYrs)))")

        // Video: 2 PB ceiling at 105 TB/yr = ~19.0 years total (~18.0 years remaining)
        expect(proj.enduranceCeilingTBWBytes == 2_000_000_000_000_000, "256 GB endurance ceiling defaults to 2 PB (2,000 TB)")
        expect(proj.enduranceCeilingRemainingYears > 17.5 && proj.enduranceCeilingRemainingYears < 18.6, "Computes remaining years to 2 PB ceiling accurately")
    }

    // 4. DriveDx 4-Tier Health Scoring & Completeness Separation
    private static func testDriveDxHealthScoringAndCompletenessSeparation() {
        print("\n-- Gate 4: DriveDx 4-Tier Health & USB Bridge Separation --")
        // Apple 99% Spare Threshold with 100% Spare must be HEALTHY (not false pre-fail)
        let refs = MacSystemTelemetryCollector.makeVideoReferenceProfiles()
        expect(refs[0].overallHealthTier == .ok && refs[0].overallHealthRating == 100, "Healthy Apple SSD (100% spare / 99% threshold / 7% wear) scores 100% OK")
        expect(refs[0].ssdLifetimeLeftPercent == 93 && refs[0].lifetimeLevel == .good, "7% used reports 93% SSD Lifetime Left (GOOD)")

        // Pre-fail on media integrity errors
        var degrading = refs[0]
        degrading.mediaAndIntegrityErrors = 3
        DriveHealthEvaluator.evaluate(snapshot: &degrading)
        expect(degrading.overallHealthTier == .preFail, "Non-zero media integrity errors trigger Pre-Fail tier")

        // Failed on critical warning bit
        var failing = refs[0]
        failing.criticalWarningBits = 0x08
        DriveHealthEvaluator.evaluate(snapshot: &failing)
        expect(failing.overallHealthTier == .failed, "NVMe read-only critical warning bit triggers Failed tier")

        // USB bridge blocked must NOT false-alarm as Failed/Pre-Fail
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

    // 5. Storage Contract & Serial Redaction Tests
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

    // 6. Live Read-Only macOS Telemetry & Embedded M-Series Engine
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

        let bundle = MacSystemTelemetryCollector.collectAllReadOnly(includeReferenceProfiles: true)
        expect(!bundle.drives.isEmpty, "Enumerates at least primary internal Mac drive + reference profiles")
        expect(!bundle.runtime.chipBrand.isEmpty, "Detects Apple Silicon SoC (\(bundle.runtime.chipBrand), \(bundle.runtime.cpuCoreCount) cores)")
        expect(bundle.runtime.isArm64Native && !bundle.runtime.isRosettaTranslated, "Verifies native arm64 execution (Rosetta not forced)")
        expect(bundle.runtime.uptimeSeconds > 0, "Reads Darwin sysctl kern.boottime uptime (\(bundle.runtime.formattedUptime))")
        expect(bundle.runtime.physicalRAMBytes > 0, "Reads physical unified RAM (\(StorageFormatter.bytes(bundle.runtime.physicalRAMBytes, decimals: 0)))")

        // Verify Force-Install / Quarantine / Rosetta advisories trigger accurately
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
        expect(advisories.count == 2 && advisories.allSatisfy(\.isWarning), "Generates Rosetta/non-M-series and Gatekeeper AppTranslocation force-install guidance")

        if let first = bundle.drives.first {
            let proj = LifespanProjector.project(snapshot: first, runtime: bundle.runtime)
            let md = DiagnosticReportFormatter.makeMarkdownReport(
                snapshot: first,
                projection: proj,
                runtime: bundle.runtime,
                topWriters: bundle.topWriters,
                redactSerial: true
            )
            expect(md.contains("PulseDisk S.M.A.R.T. & Lifespan Report"), "Generates redacted Markdown diagnostic report")
        }
    }
}
