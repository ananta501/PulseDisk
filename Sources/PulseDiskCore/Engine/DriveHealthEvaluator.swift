import Foundation

public enum DriveHealthEvaluator {
    /// Evaluates DriveDx-inspired 4-tier health status (`OK`, `Warning`, `Pre-Fail`, `Failed`),
    /// 3 key metric gauges (`Overall Health %`, `SSD Lifetime Left %`, `Thermal & Space %`),
    /// interactive plain-English S.M.A.R.T. indicators, and actionable diagnostic findings.
    /// Strictly separates Drive Health from Telemetry Completeness!
    public static func evaluate(
        snapshot: inout DriveSnapshot,
        previousSnapshot: DriveSnapshot? = nil,
        runtime: SystemRuntimeSummary? = nil,
        freeSpaceWarningPercent: Double = 15.0,
        tempWarningCelsius: Int = 65
    ) {
        var indicators: [SMARTIndicator] = []
        var findings: [DiagnosticFinding] = []
        var worstTier: HealthTier = .ok
        var healthDeductions = 0

        func escalate(_ tier: HealthTier) {
            let rank: (HealthTier) -> Int = { t in
                switch t {
                case .unknown: return 0
                case .ok: return 1
                case .warning: return 2
                case .preFail: return 3
                case .failed: return 4
                }
            }
            if rank(tier) > rank(worstTier) {
                worstTier = tier
            }
        }

        // 1. Critical Warning Bits (NVMe Log 0x02 Byte 0)
        if let cw = snapshot.criticalWarningBits {
            let status: HealthTier = (cw == 0) ? .ok : .failed
            if cw != 0 {
                escalate(.failed)
                healthDeductions += 60
                findings.append(
                    DiagnosticFinding(
                        id: "nvme-critical-warning",
                        severity: .failed,
                        title: "NVMe Critical Warning Flag Active (0x\(String(format: "%02X", cw)))",
                        detail: decodeCriticalWarningBits(cw),
                        actionStep: "Back up all critical files immediately (Time Machine or external clone) and schedule hardware service."
                    )
                )
            }
            indicators.append(
                SMARTIndicator(
                    id: "critical_warning",
                    name: "Critical Warning",
                    formattedValue: String(format: "0x%02X (%@)", cw, cw == 0 ? "Clear" : "Active Alert"),
                    rawNumericValue: UInt64(cw),
                    healthScore: cw == 0 ? 100 : 10,
                    status: status,
                    category: .preFailSafety,
                    isPreFailCritical: true,
                    plainExplanation: "Bitmask of immediate hardware emergencies reported by the NVMe controller (spare depletion, thermal critical, media read-only, or volatile memory failure).",
                    videoTakeaway: "In smartctl output, 0x00 means zero critical controller faults.",
                    recommendation: cw == 0 ? "Controller reports normal operating safety." : "Immediate full backup required."
                )
            )
        }

        // 2. Life Percentage Used & SSD Lifetime Left
        if let used = snapshot.percentageUsed {
            let lifeLeft = max(0, 100 - used)
            snapshot.ssdLifetimeLeftPercent = lifeLeft

            let level: LifetimeLevel
            let indStatus: HealthTier
            if used < 50 {
                level = .good
                indStatus = .ok
            } else if used < 80 {
                level = .average
                indStatus = .ok
            } else if used < 100 {
                level = .low
                indStatus = .warning
                escalate(.warning)
                healthDeductions += 15
                findings.append(
                    DiagnosticFinding(
                        id: "ssd-high-wear",
                        severity: .warning,
                        title: "SSD Wear Approaching Rated Design Budget (\(used)% Used)",
                        detail: "Your SSD has consumed \(used)% of its manufacturer rated endurance (\(lifeLeft)% rated life left).",
                        actionStep: "Ensure Time Machine or cloud backups run daily; inspect Top App Writers & Swap to curb unnecessary writes."
                    )
                )
            } else {
                level = .bad
                indStatus = .warning
                escalate(.warning)
                healthDeductions += 28
                findings.append(
                    DiagnosticFinding(
                        id: "ssd-wear-100-plus",
                        severity: .warning,
                        title: "Manufacturer Rated Endurance Reached (\(used)% Used)",
                        detail: "As explained in the Created Tech guide, reaching 100%+ means rated design wear is consumed — NOT guaranteed failure (many SSDs run well past 100%), though failure probability rises over time.",
                        actionStep: "Keep verified daily backups and watch 'Available Spare' & 'Media Integrity Errors' closely."
                    )
                )
            }
            snapshot.lifetimeLevel = level

            let prevDelta: String? = {
                guard let prevUsed = previousSnapshot?.percentageUsed, used != prevUsed else { return nil }
                let diff = used - prevUsed
                return diff > 0 ? "+\(diff)% since last snapshot" : "\(diff)%"
            }()

            indicators.append(
                SMARTIndicator(
                    id: "percentage_used",
                    name: "Life Percentage Used",
                    formattedValue: "\(used)% used (\(lifeLeft)% rated left)",
                    rawNumericValue: UInt64(max(0, used)),
                    healthScore: max(5, lifeLeft),
                    status: indStatus,
                    category: .wearAndEndurance,
                    isPreFailCritical: false,
                    deltaText: prevDelta,
                    plainExplanation: "Manufacturer estimate of NAND flash wear consumed based on actual erase/program cycles vs. design endurance. Can exceed 100%.",
                    videoTakeaway: "Created Tech Highlight: \(used)% used does NOT mean \(used)% of disk space is full! And hitting 100% doesn't mean instant death — many 256 GB Mac SSDs survive 2 PB+ of writes.",
                    recommendation: used < 80 ? "Healthy flash wear trajectory." : "Maintain regular backups and monitor Available Spare."
                )
            )
        } else {
            snapshot.ssdLifetimeLeftPercent = nil
            snapshot.lifetimeLevel = .unknown
        }

        // 3. Available Spare & Threshold (True Pre-Fail Reserve Block Pool)
        if let spare = snapshot.availableSparePercent {
            let threshold = snapshot.availableSpareThresholdPercent ?? 10
            let status: HealthTier
            if spare < threshold {
                status = .failed
                escalate(.failed)
                healthDeductions += 55
                findings.append(
                    DiagnosticFinding(
                        id: "spare-below-threshold",
                        severity: .failed,
                        title: "Available Spare Dropped Below Threshold (\(spare)% < \(threshold)%)",
                        detail: "Reserve NAND flash blocks used to replace worn cells are exhausted below the controller's safety threshold.",
                        actionStep: "Back up immediately and replace drive / service Mac."
                    )
                )
            } else if spare <= threshold && threshold < 95 && spare < 95 {
                status = .preFail
                escalate(.preFail)
                healthDeductions += 35
            } else if spare < 90 && threshold == 99 {
                // Note: Apple Silicon SSDs often report Available Spare = 100%, Threshold = 99%!
                // Only warn when spare actually drops below 100% on Apple's 99%-threshold controllers.
                status = .preFail
                escalate(.preFail)
                healthDeductions += 35
                findings.append(
                    DiagnosticFinding(
                        id: "apple-spare-drop",
                        severity: .preFail,
                        title: "Reserve Flash Pool Degrading (\(spare)% Available)",
                        detail: "Spare replacement NAND blocks have dropped significantly.",
                        actionStep: "Verify backups and watch for Media & Data Integrity Errors."
                    )
                )
            } else {
                status = .ok
            }

            indicators.append(
                SMARTIndicator(
                    id: "available_spare",
                    name: "Available Spare Blocks",
                    formattedValue: "\(spare)% (Threshold: \(threshold)%)",
                    rawNumericValue: UInt64(max(0, spare)),
                    healthScore: max(0, min(100, spare)),
                    status: status,
                    category: .preFailSafety,
                    isPreFailCritical: true,
                    plainExplanation: "Percentage of factory-provisioned spare NAND flash blocks still healthy and ready to replace retiring cells.",
                    videoTakeaway: "Apple Silicon SSDs commonly show 100% Available Spare with a 99% Available Spare Threshold when healthy.",
                    recommendation: status == .ok ? "Full reserve block pool intact." : "Back up important data immediately."
                )
            )
        }

        // 4. Media & Data Integrity Errors (Pre-Fail Critical)
        if let mediaErr = snapshot.mediaAndIntegrityErrors {
            let status: HealthTier
            if mediaErr == 0 {
                status = .ok
            } else if mediaErr < 10 {
                status = .preFail
                escalate(.preFail)
                healthDeductions += 35
                findings.append(
                    DiagnosticFinding(
                        id: "media-integrity-errors",
                        severity: .preFail,
                        title: "\(mediaErr) Uncorrectable Media / Integrity Error(s) Detected",
                        detail: "The SSD controller encountered unrecoverable ECC/CRC flash read errors. DriveDx classifies non-zero media errors as a strong Pre-Fail indicator.",
                        actionStep: "Back up critical files right away and monitor whether this counter increments."
                    )
                )
            } else {
                status = .failed
                escalate(.failed)
                healthDeductions += 60
                findings.append(
                    DiagnosticFinding(
                        id: "media-integrity-severe",
                        severity: .failed,
                        title: "Severe Media Integrity Errors (\(mediaErr))",
                        detail: "Multiple unrecoverable NAND flash read failures have occurred.",
                        actionStep: "Stop relying on this drive for primary data and back up immediately."
                    )
                )
            }

            let delta: String? = {
                guard let prev = previousSnapshot?.mediaAndIntegrityErrors, mediaErr > prev else { return nil }
                return "+\(mediaErr - prev) new error(s)"
            }()

            indicators.append(
                SMARTIndicator(
                    id: "media_errors",
                    name: "Media & Data Integrity Errors",
                    formattedValue: "\(mediaErr)",
                    rawNumericValue: mediaErr,
                    healthScore: mediaErr == 0 ? 100 : (mediaErr < 10 ? 35 : 5),
                    status: status,
                    category: .preFailSafety,
                    isPreFailCritical: true,
                    deltaText: delta,
                    plainExplanation: "Count of unrecovered data integrity occurrences where the controller could not read data even after error-correction (ECC).",
                    recommendation: mediaErr == 0 ? "Zero media integrity errors." : "Back up data immediately."
                )
            )
        }

        // 5. Data Units Written (TBW) & Data Units Read
        if let written = snapshot.totalBytesWritten {
            let delta: String? = {
                guard let prev = previousSnapshot?.totalBytesWritten, written > prev else { return nil }
                return "+\(StorageFormatter.bytes(written - prev)) since last check"
            }()

            let driveWritesPerCapacity: String = {
                guard snapshot.totalCapacityBytes > 0 else { return "" }
                let dw = Double(written) / Double(snapshot.totalCapacityBytes)
                return String(format: " (%.1f× drive capacity)", dw)
            }()

            indicators.append(
                SMARTIndicator(
                    id: "data_units_written",
                    name: "Data Units Written (Total TBW)",
                    formattedValue: "\(StorageFormatter.bytes(written))\(driveWritesPerCapacity)",
                    rawNumericValue: written,
                    healthScore: 100,
                    status: .ok,
                    category: .workloadTraffic,
                    isPreFailCritical: false,
                    deltaText: delta,
                    plainExplanation: "Total cumulative host bytes written to the SSD over its entire lifespan. NAND flash wears slightly on program/erase cycles.",
                    videoTakeaway: "Created Tech Example: 4.34 TB on a new 4 TB Pro vs. 105 TB in 1 year on an 8 GB M1 Air under heavy Rosetta & swap load.",
                    recommendation: "Divide by active days in the Trajectory tab to track your personal GB/day write rate."
                )
            )
        }

        if let readBytes = snapshot.totalBytesRead {
            indicators.append(
                SMARTIndicator(
                    id: "data_units_read",
                    name: "Data Units Read",
                    formattedValue: StorageFormatter.bytes(readBytes),
                    rawNumericValue: readBytes,
                    healthScore: 100,
                    status: .ok,
                    category: .workloadTraffic,
                    isPreFailCritical: false,
                    plainExplanation: "Total cumulative host bytes read from the SSD over its lifespan. Reading data causes virtually zero NAND flash wear.",
                    videoTakeaway: "High read totals are completely harmless to SSD lifespan."
                )
            )
        }

        if snapshot.bootBytesWritten > 0 || snapshot.bootBytesRead > 0 {
            indicators.append(
                SMARTIndicator(
                    id: "boot_session_io",
                    name: "Current Boot Session I/O",
                    formattedValue: "\(StorageFormatter.bytes(snapshot.bootBytesWritten)) written · \(StorageFormatter.bytes(snapshot.bootBytesRead)) read",
                    rawNumericValue: snapshot.bootBytesWritten,
                    healthScore: 100,
                    status: .ok,
                    category: .workloadTraffic,
                    isPreFailCritical: false,
                    plainExplanation: "Bytes written and read since your Mac was last restarted, enabling Created Tech's live current-session GB/day calculation."
                )
            )
        }

        // 6. SATA Reallocated Sectors & Cable CRC Errors (DriveDx Case Studies!)
        if let realloc = snapshot.reallocatedSectors {
            let status: HealthTier = realloc == 0 ? .ok : (realloc < 8 ? .preFail : .failed)
            if realloc > 0 {
                escalate(status)
                healthDeductions += (realloc < 8 ? 30 : 55)
                findings.append(
                    DiagnosticFinding(
                        id: "reallocated-sectors",
                        severity: status,
                        title: "\(realloc) Reallocated Bad Sector(s)",
                        detail: "Damaged flash/media blocks had to be remapped to spare sectors.",
                        actionStep: "Back up data and watch if reallocated count continues rising."
                    )
                )
            }
            indicators.append(
                SMARTIndicator(
                    id: "reallocated_sectors",
                    name: "Reallocated Sector Count (#5)",
                    formattedValue: "\(realloc)",
                    rawNumericValue: realloc,
                    healthScore: realloc == 0 ? 100 : 25,
                    status: status,
                    category: .preFailSafety,
                    isPreFailCritical: true,
                    plainExplanation: "Count of bad sectors remapped to the drive's spare area."
                )
            )
        }

        if let crc = snapshot.crcErrorCount, crc > 0 {
            escalate(.warning)
            healthDeductions += 8
            findings.append(
                DiagnosticFinding(
                    id: "udma-crc-cable",
                    severity: .warning,
                    title: "Interface Cable / Enclosure CRC Errors (\(crc))",
                    detail: "DriveDx Case Study insight: UDMA CRC errors indicate a flaky SATA/USB cable or dock connection rather than worn NAND flash.",
                    actionStep: "Inspect or replace the USB-C / Thunderbolt / SATA cable if freezes occur."
                )
            )
            indicators.append(
                SMARTIndicator(
                    id: "udma_crc_errors",
                    name: "UDMA CRC Error Count (#199)",
                    formattedValue: "\(crc)",
                    rawNumericValue: crc,
                    healthScore: 78,
                    status: .warning,
                    category: .preFailSafety,
                    isPreFailCritical: false,
                    plainExplanation: "Data transfer checksum errors between the Mac and drive controller — almost always caused by a loose or damaged cable/enclosure."
                )
            )
        }

        // 7. Temperature, Power-On Hours, Power Cycles & Unsafe Shutdowns
        var thermalSpaceScore = 100
        if let temp = snapshot.temperatureCelsius {
            let tempStatus: HealthTier
            if temp >= 78 {
                tempStatus = .preFail
                escalate(.preFail)
                thermalSpaceScore -= 45
                findings.append(
                    DiagnosticFinding(
                        id: "ssd-overheating",
                        severity: .preFail,
                        title: "Critical SSD Temperature (\(temp) °C)",
                        detail: "Sustained temperatures above 75 °C trigger heavy NVMe thermal throttling and accelerate charge leakage.",
                        actionStep: "Improve airflow or add a heatsink to external Thunderbolt/USB4 enclosures."
                    )
                )
            } else if temp >= tempWarningCelsius {
                tempStatus = .warning
                escalate(.warning)
                thermalSpaceScore -= 22
                findings.append(
                    DiagnosticFinding(
                        id: "ssd-warm",
                        severity: .warning,
                        title: "Elevated Drive Temperature (\(temp) °C)",
                        detail: "Drive is running warm; NVMe controllers typically begin thermal throttling around 70 °C.",
                        actionStep: "Check enclosure ventilation during sustained video renders or large transfers."
                    )
                )
            } else {
                tempStatus = .ok
            }

            indicators.append(
                SMARTIndicator(
                    id: "temperature",
                    name: "Composite Temperature",
                    formattedValue: "\(temp) °C",
                    rawNumericValue: UInt64(max(0, temp)),
                    healthScore: temp < 55 ? 100 : (temp < 70 ? 78 : 35),
                    status: tempStatus,
                    category: .thermalAndPower,
                    isPreFailCritical: false,
                    plainExplanation: "Live SSD controller & NAND flash composite temperature.",
                    recommendation: temp < tempWarningCelsius ? "Cool, non-throttling operating range." : "Allow drive to cool or improve airflow."
                )
            )
        }

        if let poh = snapshot.powerOnHours {
            let days = Double(poh) / 24.0
            indicators.append(
                SMARTIndicator(
                    id: "power_on_hours",
                    name: "Power-On Hours",
                    formattedValue: String(format: "%llu hrs (%.1f active days)", poh, days),
                    rawNumericValue: poh,
                    healthScore: 100,
                    status: .ok,
                    category: .thermalAndPower,
                    plainExplanation: "Cumulative hours the SSD controller has been powered in an active I/O state (excludes deep Mac sleep)."
                )
            )
        }

        if let cycles = snapshot.powerCycles {
            indicators.append(
                SMARTIndicator(
                    id: "power_cycles",
                    name: "Power Cycle Count",
                    formattedValue: "\(cycles)",
                    rawNumericValue: cycles,
                    healthScore: 100,
                    status: .ok,
                    category: .thermalAndPower,
                    plainExplanation: "Total number of full power-on / power-off transitions."
                )
            )
        }

        if let unsafe = snapshot.unsafeShutdowns {
            indicators.append(
                SMARTIndicator(
                    id: "unsafe_shutdowns",
                    name: "Unsafe Shutdowns",
                    formattedValue: "\(unsafe)",
                    rawNumericValue: unsafe,
                    healthScore: unsafe < 50 ? 100 : 85,
                    status: .ok,
                    category: .thermalAndPower,
                    plainExplanation: "Count of unexpected power losses or hard forced restarts before the OS sent a clean NVMe shutdown notification."
                )
            )
        }

        // 8. DriveDx Free-Space Monitoring & Write Amplification Guard
        let freePct = snapshot.freeSpacePercent
        if snapshot.totalCapacityBytes > 0 && freePct < freeSpaceWarningPercent {
            let lowSeverity: HealthTier = freePct < 7.0 ? .preFail : .warning
            escalate(lowSeverity)
            thermalSpaceScore -= (freePct < 7.0 ? 35 : 18)
            findings.append(
                DiagnosticFinding(
                    id: "low-free-space",
                    severity: lowSeverity,
                    title: String(format: "Low Free Storage Headroom (%.1f%% Free — %@ Available)", freePct, StorageFormatter.bytes(snapshot.availableCapacityBytes)),
                    detail: "When an SSD drops below 10–15% free space, APFS & NAND garbage collection must repeatedly shuffle partially full blocks (Write Amplification), accelerating SSD wear and slowing macOS swap.",
                    actionStep: "Keep at least 15% (\(StorageFormatter.bytes(UInt64(Double(snapshot.totalCapacityBytes) * 0.15)))) free on your SSD to minimize write amplification."
                )
            )
        }

        // 9. Swap Memory Pressure Insight (Created Tech Video M1 8GB RAM Insight)
        if snapshot.isInternal, !snapshot.isReferenceProfile, let rt = runtime, rt.swapUsedBytes > 2_000_000_000 {
            findings.append(
                DiagnosticFinding(
                    id: "swap-memory-active",
                    severity: .ok,
                    title: "Active macOS Swap Memory Detected (\(StorageFormatter.bytes(rt.swapUsedBytes)) in Swap)",
                    detail: "Created Tech Video Insight: Heavy unified memory pressure or non-native apps spill RAM into SSD swap files, increasing daily GB written.",
                    actionStep: "Close idle browser tabs or memory-heavy background apps if you want to lower daily SSD write volume."
                )
            )
        }

        // 10. Separate Telemetry Completeness Notice from Hardware Failure!
        switch snapshot.completeness {
        case .usbBridgeBlocked:
            if snapshot.smartOverallPassed == nil {
                worstTier = .unknown
            }
            findings.append(
                DiagnosticFinding(
                    id: "usb-bridge-blocked",
                    severity: .unknown,
                    title: "External USB Bridge Blocks S.M.A.R.T. Pass-Through",
                    detail: "macOS's user-space USB stack or your enclosure's bridge chip filtered S.M.A.R.T. commands. This is an enclosure limitation, NOT a failing SSD.",
                    actionStep: "Thunderbolt 3/4/5 enclosures expose native NVMe S.M.A.R.T. automatically; cooperative USB-NVMe chips work when smartmontools (`brew install smartmontools`) is installed."
                )
            )
        case .basicOSOnly:
            if snapshot.smartOverallPassed == nil && snapshot.percentageUsed == nil {
                worstTier = .unknown
            }
            if runtime?.smartctlPath == nil {
                findings.append(
                    DiagnosticFinding(
                        id: "install-smartmontools-tip",
                        severity: .unknown,
                        title: "Install smartmontools for Full Dual-Source Verification",
                        detail: "PulseDisk is currently reading macOS volume & I/O counters. Installing smartmontools (`brew install smartmontools`) unlocks full `smartctl --json=c` NVMe/SATA diagnostics.",
                        actionStep: "Click 'Copy brew install smartmontools' in the left sidebar, run it once in Terminal, then press ⌘R in PulseDisk."
                    )
                )
            }
        default:
            break
        }

        if snapshot.smartOverallPassed == false {
            escalate(.failed)
            healthDeductions += 70
        }

        snapshot.overallHealthTier = worstTier
        snapshot.overallHealthRating = max(0, min(100, 100 - healthDeductions))
        snapshot.thermalAndSpaceRating = max(10, min(100, thermalSpaceScore))
        snapshot.indicators = indicators
        snapshot.findings = findings
    }

    private static func decodeCriticalWarningBits(_ bits: UInt8) -> String {
        var reasons: [String] = []
        if (bits & 0x01) != 0 { reasons.append("Available spare space has fallen below threshold") }
        if (bits & 0x02) != 0 { reasons.append("Temperature exceeded critical threshold") }
        if (bits & 0x04) != 0 { reasons.append("NVM subsystem reliability degraded due to media/internal errors") }
        if (bits & 0x08) != 0 { reasons.append("Media placed in read-only mode") }
        if (bits & 0x10) != 0 { reasons.append("Volatile memory backup device failed") }
        return reasons.isEmpty ? "Controller asserted non-zero critical warning bitmask." : reasons.joined(separator: "; ") + "."
    }
}
