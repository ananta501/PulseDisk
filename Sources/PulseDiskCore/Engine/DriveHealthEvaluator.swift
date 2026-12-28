import Foundation

public enum DriveHealthEvaluator {
    /// Evaluates 4-tier health status (`OK`, `Warning`, `Pre-Fail`, `Failed`),
    /// 3 key metric gauges (`Overall Health %`, `SSD Lifetime Left %`, `Thermal & Space %`),
    /// plain-English S.M.A.R.T. indicators, and actionable diagnostic findings.
    /// Strictly separates Drive Health from Telemetry Completeness.
    public static func evaluate(
        snapshot: inout DriveSnapshot,
        previousSnapshot: DriveSnapshot? = nil,
        runtime: SystemRuntimeSummary? = nil,
        freeSpaceWarningPercent: Double = 15.0,
        tempWarningCelsius: Int = 65
    ) {
        var indicators: [SMARTIndicator] = []
        var findings: [DiagnosticFinding] = []
        var breakdown: [HealthScoreBreakdownItem] = []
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

        // 1. Critical Warning Bits (NVMe Log 0x02 Byte 0) — severity per bit, not "any bit = failed".
        //    0x02 (temperature) clears when the drive cools, so it is a warning, not a failure.
        if let cw = snapshot.criticalWarningBits {
            let status = criticalWarningSeverity(cw)
            let cwDeduction = cw != 0 ? deduction(for: status) : 0
            if cw != 0 {
                escalate(status)
                healthDeductions += cwDeduction
                findings.append(
                    DiagnosticFinding(
                        id: "nvme-critical-warning",
                        severity: status,
                        title: "Drive raised a critical warning (0x\(String(format: "%02X", cw)))",
                        detail: decodeCriticalWarningBits(cw),
                        actionStep: status == .warning
                            ? "Let the drive cool and check airflow; this clears by itself once the temperature drops."
                            : "Back up all important files now (Time Machine or a clone) and arrange service."
                    )
                )
            }
            breakdown.append(
                HealthScoreBreakdownItem(
                    id: "critical_warning",
                    label: "Critical Warnings",
                    detail: cw == 0 ? "0x00 (Clear)" : String(format: "0x%02X Active", cw),
                    deduction: cwDeduction,
                    status: status
                )
            )
            indicators.append(
                SMARTIndicator(
                    id: "critical_warning",
                    name: "Critical Warning",
                    formattedValue: String(format: "0x%02X (%@)", cw, cw == 0 ? "Clear" : "Active"),
                    rawNumericValue: UInt64(cw),
                    healthScore: cw == 0 ? 100 : (status == .warning ? 70 : 10),
                    status: status,
                    category: .preFailSafety,
                    isPreFailCritical: true,
                    plainExplanation: "Emergency flags from the NVMe controller: spare blocks low, too hot, reliability degraded, read-only mode, or backup-power failure.",
                    technicalNote: cw == 0 ? "0x00 means no alarms." : decodeCriticalWarningBits(cw),
                    recommendation: cw == 0 ? "No alarms." : (status == .warning ? "Let it cool." : "Back up immediately.")
                )
            )
        }

        // 2. Life Percentage Used & SSD Lifetime Left
        if let used = snapshot.percentageUsed {
            let lifeLeft = max(0, 100 - used)
            snapshot.ssdLifetimeLeftPercent = lifeLeft

            let level: LifetimeLevel
            let indStatus: HealthTier
            let wearDeduction: Int
            if used < 50 {
                level = .good
                indStatus = .ok
                wearDeduction = 0
            } else if used < 80 {
                level = .average
                indStatus = .ok
                // Smooth linear transition from -1 pt at 50% wear to -10 pts at 79% wear (no cliff at 80%).
                wearDeduction = 1 + Int(((Double(used - 50) / 29.0) * 9.0).rounded())
                healthDeductions += wearDeduction
            } else if used < 100 {
                level = .low
                indStatus = .warning
                wearDeduction = 15
                escalate(.warning)
                healthDeductions += wearDeduction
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
                wearDeduction = 28
                escalate(.warning)
                healthDeductions += wearDeduction
                findings.append(
                    DiagnosticFinding(
                        id: "ssd-wear-100-plus",
                        severity: .warning,
                        title: "Manufacturer Rated Endurance Reached (\(used)% Used)",
                        detail: "Reaching 100%+ means the drive has passed its conservative rated flash-wear budget, not necessarily immediate failure — however, long-term retention risk increases past design limits.",
                        actionStep: "Keep verified daily backups and watch 'Available Spare' & 'Media Integrity Errors' closely."
                    )
                )
            }
            snapshot.lifetimeLevel = level

            let wearFormatted: String = used > 100
                ? "\(used)% used (\(used - 100)% past rated TBW)"
                : "\(used)% used (\(lifeLeft)% rated left)"

            breakdown.append(
                HealthScoreBreakdownItem(
                    id: "flash_wear",
                    label: "Flash Wear",
                    detail: used > 100 ? "\(used)% used (past rated TBW)" : "\(used)% used · \(lifeLeft)% life left",
                    deduction: wearDeduction,
                    status: indStatus
                )
            )

            let prevDelta: String? = {
                guard let prevUsed = previousSnapshot?.percentageUsed, used != prevUsed else { return nil }
                let diff = used - prevUsed
                return diff > 0 ? "+\(diff)% since last snapshot" : "\(diff)%"
            }()

            indicators.append(
                SMARTIndicator(
                    id: "percentage_used",
                    name: "Life Percentage Used",
                    formattedValue: wearFormatted,
                    rawNumericValue: UInt64(max(0, used)),
                    healthScore: max(5, lifeLeft),
                    status: indStatus,
                    category: .wearAndEndurance,
                    isPreFailCritical: false,
                    deltaText: prevDelta,
                    plainExplanation: "Manufacturer estimate of NAND flash wear consumed based on actual erase/program cycles vs. design endurance. Can exceed 100%.",
                    technicalNote: "Important: \(used)% wear does NOT mean \(used)% of storage capacity is full. Modern NVMe SSDs frequently continue operating past 100% rated endurance when spare blocks remain healthy.",
                    recommendation: used < 80 ? "Healthy flash wear trajectory." : "Maintain regular backups and monitor Available Spare."
                )
            )
        } else {
            snapshot.ssdLifetimeLeftPercent = nil
            snapshot.lifetimeLevel = .unknown
        }

        // 3. Available Spare vs. the controller's own threshold.
        if let spare = snapshot.availableSparePercent {
            let threshold = snapshot.availableSpareThresholdPercent ?? 10
            let status = spareSeverity(spare: spare, threshold: threshold)
            let spareDeduction = status != .ok ? deduction(for: status) : 0
            if status != .ok {
                escalate(status)
                healthDeductions += spareDeduction
                let title: String
                let action: String
                switch status {
                case .failed:
                    title = "Spare blocks nearly used up (\(spare)% left)"
                    action = "Back up now and replace the drive or service the Mac."
                case .preFail:
                    title = "Spare blocks running low (\(spare)% left)"
                    action = "Back up now and check this again every week."
                default:
                    title = "Spare blocks are being used (\(spare)% left)"
                    action = "Normal for an older drive. Keep backups current and watch this value."
                }
                findings.append(
                    DiagnosticFinding(
                        id: "available-spare",
                        severity: status,
                        title: title,
                        detail: "The drive keeps reserve flash to replace worn cells. Its warning level is \(threshold)%.",
                        actionStep: action
                    )
                )
            }

            breakdown.append(
                HealthScoreBreakdownItem(
                    id: "available_spare",
                    label: "Available Spare Blocks",
                    detail: "\(spare)% left (threshold \(threshold)%)",
                    deduction: spareDeduction,
                    status: status
                )
            )

            indicators.append(
                SMARTIndicator(
                    id: "available_spare",
                    name: "Available Spare Blocks",
                    formattedValue: "\(spare)% (warning level \(threshold)%)",
                    rawNumericValue: UInt64(max(0, spare)),
                    healthScore: max(0, min(100, spare)),
                    status: status,
                    category: .preFailSafety,
                    isPreFailCritical: true,
                    plainExplanation: "Share of the factory reserve flash still available to replace worn cells.",
                    technicalNote: threshold >= 90
                        ? "Apple SSDs report a 99% warning level, so any use of spare blocks trips it. PulseDisk judges these drives by the spare value itself."
                        : "The drive flags itself as critical when spare falls below \(threshold)%.",
                    recommendation: status == .ok ? "Reserve pool intact." : "Keep backups current."
                )
            )
        }

        // 4. Media & Data Integrity Errors (Pre-Fail Critical)
        if let mediaErr = snapshot.mediaAndIntegrityErrors {
            let status: HealthTier
            let mediaDeduction: Int
            if mediaErr == 0 {
                status = .ok
                mediaDeduction = 0
            } else if mediaErr < 10 {
                status = .preFail
                mediaDeduction = 35
                escalate(.preFail)
                healthDeductions += mediaDeduction
                findings.append(
                    DiagnosticFinding(
                        id: "media-integrity-errors",
                        severity: .preFail,
                        title: "\(mediaErr) Uncorrectable Media / Integrity Error(s) Detected",
                        detail: "The SSD controller encountered unrecoverable ECC/CRC flash read errors — a strong early Pre-Fail warning indicator.",
                        actionStep: "Back up critical files right away and monitor whether this counter increments."
                    )
                )
            } else {
                status = .failed
                mediaDeduction = 60
                escalate(.failed)
                healthDeductions += mediaDeduction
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
            breakdown.append(
                HealthScoreBreakdownItem(
                    id: "media_errors",
                    label: "Media & Integrity Errors",
                    detail: mediaErr == 0 ? "0 uncorrectable errors" : "\(mediaErr) uncorrectable error(s)",
                    deduction: mediaDeduction,
                    status: status
                )
            )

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
                    technicalNote: "Higher total writes on compact Macs are often driven by unified memory swap, video exports, or build caches.",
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
                    technicalNote: "High cumulative read volume is completely harmless to SSD flash longevity."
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
                    plainExplanation: "Bytes written and read since your Mac was last restarted, enabling real-time current-session GB/day pace tracking."
                )
            )
        }

        // 6. SATA Reallocated Sectors & Cable CRC Errors
        if let realloc = snapshot.reallocatedSectors {
            let status: HealthTier = realloc == 0 ? .ok : (realloc < 8 ? .preFail : .failed)
            let reallocDed = realloc == 0 ? 0 : (realloc < 8 ? 30 : 55)
            if realloc > 0 {
                escalate(status)
                healthDeductions += reallocDed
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
            breakdown.append(
                HealthScoreBreakdownItem(
                    id: "reallocated_sectors",
                    label: "Reallocated Sectors (#5)",
                    detail: "\(realloc) remapped",
                    deduction: reallocDed,
                    status: status
                )
            )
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

        // 6b. SATA failure predictors (#187, #197, #198) — the strongest single predictors of drive failure.
        let sataCounters: [(id: String, name: String, value: UInt64?, explain: String)] = [
            ("reported_uncorrect", "Reported Uncorrectable Errors (#187)", snapshot.reportedUncorrectable,
             "Reads the drive could not fix with error correction."),
            ("pending_sectors", "Pending Sectors (#197)", snapshot.pendingSectors,
             "Unreadable sectors waiting to be remapped."),
            ("offline_uncorrectable", "Offline Uncorrectable (#198)", snapshot.offlineUncorrectable,
             "Sectors that failed the drive's own background scan.")
        ]
        for counter in sataCounters {
            guard let value = counter.value else { continue }
            let status: HealthTier = value == 0 ? .ok : (value < 10 ? .preFail : .failed)
            let cDed = value > 0 ? deduction(for: status) : 0
            if value > 0 {
                escalate(status)
                healthDeductions += cDed
                findings.append(
                    DiagnosticFinding(
                        id: counter.id,
                        severity: status,
                        title: "\(value) \(counter.name.components(separatedBy: " (").first ?? counter.name)",
                        detail: counter.explain,
                        actionStep: "Back up now. If this number grows, replace the drive."
                    )
                )
            }
            breakdown.append(
                HealthScoreBreakdownItem(
                    id: counter.id,
                    label: counter.name,
                    detail: "\(value)",
                    deduction: cDed,
                    status: status
                )
            )
            indicators.append(
                SMARTIndicator(
                    id: counter.id,
                    name: counter.name,
                    formattedValue: "\(value)",
                    rawNumericValue: value,
                    healthScore: value == 0 ? 100 : (value < 10 ? 35 : 5),
                    status: status,
                    category: .preFailSafety,
                    isPreFailCritical: true,
                    plainExplanation: counter.explain
                )
            )
        }

        if let failing = snapshot.failingAttributes, !failing.isEmpty {
            let failDed = deduction(for: .failed)
            escalate(.failed)
            healthDeductions += failDed
            breakdown.append(
                HealthScoreBreakdownItem(
                    id: "attribute_threshold_failed",
                    label: "Threshold Failure",
                    detail: failing.joined(separator: ", "),
                    deduction: failDed,
                    status: .failed
                )
            )
            findings.append(
                DiagnosticFinding(
                    id: "attribute-threshold-failed",
                    severity: .failed,
                    title: "Drive reports a value past its failure threshold",
                    detail: "The drive's own firmware flags: \(failing.joined(separator: ", ")).",
                    actionStep: "Back up immediately and replace the drive."
                )
            )
        }

        if let crc = snapshot.crcErrorCount, crc > 0 {
            escalate(.warning)
            healthDeductions += 8
            breakdown.append(
                HealthScoreBreakdownItem(
                    id: "udma_crc_errors",
                    label: "Interface CRC Errors (#199)",
                    detail: "\(crc) cable/bus error(s)",
                    deduction: 8,
                    status: .warning
                )
            )
            findings.append(
                DiagnosticFinding(
                    id: "udma-crc-cable",
                    severity: .warning,
                    title: "Interface Cable / Enclosure CRC Errors (\(crc))",
                    detail: "UDMA CRC errors indicate a flaky SATA/USB cable, dock, or enclosure connection rather than worn NAND flash.",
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
            // Heat slows a drive down (throttling) but is not itself a sign of failure: warning at most.
            let severeHeat = max(78, tempWarningCelsius + 10)
            let tempStatus: HealthTier = temp >= tempWarningCelsius ? .warning : .ok
            let tempDed: Int
            if temp >= severeHeat {
                escalate(.warning)
                thermalSpaceScore -= 45
                tempDed = 10
                healthDeductions += tempDed
                findings.append(
                    DiagnosticFinding(
                        id: "ssd-overheating",
                        severity: .warning,
                        title: "Drive is very hot (\(temp) °C)",
                        detail: "Above about 75 °C NVMe drives slow themselves down to cool off. Long periods this hot also shorten data retention.",
                        actionStep: "Improve airflow, or add a heatsink to an external enclosure."
                    )
                )
            } else if temp >= tempWarningCelsius {
                escalate(.warning)
                thermalSpaceScore -= 22
                tempDed = 5
                healthDeductions += tempDed
                findings.append(
                    DiagnosticFinding(
                        id: "ssd-warm",
                        severity: .warning,
                        title: "Drive is running warm (\(temp) °C)",
                        detail: "Above your \(tempWarningCelsius) °C warning level. Many NVMe drives start throttling around 70 °C.",
                        actionStep: "Check ventilation during long exports or large copies."
                    )
                )
            } else {
                tempDed = 0
            }

            breakdown.append(
                HealthScoreBreakdownItem(
                    id: "temperature",
                    label: "Composite Temperature",
                    detail: "\(temp) °C (safe below \(tempWarningCelsius) °C)",
                    deduction: tempDed,
                    status: tempStatus
                )
            )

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

        // 8. Free-Space Monitoring & Write Amplification Guard
        let freePct = snapshot.freeSpacePercent
        if snapshot.hasKnownFreeSpace {
            if freePct < freeSpaceWarningPercent {
                // Low space speeds up wear but does not mean the hardware is failing: warning only.
                let lowSeverity: HealthTier = .warning
                let spaceDed = freePct < 7.0 ? 10 : 5
                escalate(lowSeverity)
                thermalSpaceScore -= (freePct < 7.0 ? 35 : 18)
                healthDeductions += spaceDed
                breakdown.append(
                    HealthScoreBreakdownItem(
                        id: "free_space",
                        label: "Free Storage Headroom",
                        detail: String(format: "%.1f%% free (below %.0f%% target)", freePct, freeSpaceWarningPercent),
                        deduction: spaceDed,
                        status: lowSeverity
                    )
                )
                findings.append(
                    DiagnosticFinding(
                        id: "low-free-space",
                        severity: lowSeverity,
                        title: String(format: "Low Free Storage Headroom (%.1f%% Free — %@ Available)", freePct, StorageFormatter.bytes(snapshot.availableCapacityBytes)),
                        detail: "When an SSD drops below 10–15% free space, APFS & NAND garbage collection must repeatedly shuffle partially full blocks (Write Amplification), accelerating SSD wear and slowing macOS swap.",
                        actionStep: "Keep at least \(Int(freeSpaceWarningPercent))% (\(StorageFormatter.bytes(UInt64(Double(snapshot.volumeCapacityBytes ?? snapshot.totalCapacityBytes) * freeSpaceWarningPercent / 100.0)))) free to minimise write amplification."
                    )
                )
            } else {
                breakdown.append(
                    HealthScoreBreakdownItem(
                        id: "free_space",
                        label: "Free Storage Headroom",
                        detail: String(format: "%.1f%% free", freePct),
                        deduction: 0,
                        status: .ok
                    )
                )
            }
        }

        // 9. Swap Memory Pressure Insight
        if snapshot.isInternal, !snapshot.isReferenceProfile, let rt = runtime, rt.swapUsedBytes > 2_000_000_000 {
            findings.append(
                DiagnosticFinding(
                    id: "swap-memory-active",
                    severity: .ok,
                    title: "Active macOS Swap Memory Detected (\(StorageFormatter.bytes(rt.swapUsedBytes)) in Swap)",
                    detail: "Sustained unified memory pressure spills RAM pages into SSD swap files, increasing daily GB written.",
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
                    actionStep: "Thunderbolt 3/4/5 enclosures expose native NVMe S.M.A.R.T. on macOS automatically. macOS's built-in USB driver blocks S.M.A.R.T. pass-through on most USB enclosures; free space and Speed Test still work normally."
                )
            )
        case .basicOSOnly:
            if snapshot.smartOverallPassed == nil && snapshot.percentageUsed == nil {
                worstTier = .unknown
            }
            findings.append(
                DiagnosticFinding(
                    id: "sandbox-or-os-limited-telemetry",
                    severity: .unknown,
                    title: "Operating in Restricted / Containerized Telemetry Scope",
                    detail: "PulseDisk detected volume & I/O counters, while direct hardware S.M.A.R.T. registers were masked by the current OS sandbox or virtual disk layer.",
                    actionStep: "Launch PulseDisk.app directly on macOS (outside restricted CLI sandboxes) for full built-in NVMe & smartmontools 7.5 hardware telemetry."
                )
            )
        default:
            break
        }

        if snapshot.dualSourceVerification == .mismatch, let mismatchDetail = snapshot.dualSourceMismatchDetail {
            findings.append(
                DiagnosticFinding(
                    id: "dual-source-mismatch",
                    severity: .ok,
                    title: "Dual-source S.M.A.R.T. reading notice",
                    detail: mismatchDetail,
                    actionStep: "Refresh telemetry once; if persistent, check S.M.A.R.T. details for both readings."
                )
            )
        }

        if snapshot.smartOverallPassed == false {
            escalate(.failed)
            healthDeductions += 70
            breakdown.append(
                HealthScoreBreakdownItem(
                    id: "smart_overall_passed",
                    label: "Drive Self-Assessment",
                    detail: "FAILED",
                    deduction: 70,
                    status: .failed
                )
            )
            if !findings.contains(where: { $0.severity == .failed }) {
                findings.append(
                    DiagnosticFinding(
                        id: "smart-overall-failed",
                        severity: .failed,
                        title: "The drive's own health check says FAILED",
                        detail: "The drive's firmware reports that its overall S.M.A.R.T. self-assessment did not pass.",
                        actionStep: "Back up immediately and replace the drive."
                    )
                )
            }
        } else if snapshot.smartOverallPassed == true {
            breakdown.append(
                HealthScoreBreakdownItem(
                    id: "smart_overall_passed",
                    label: "Drive Self-Assessment",
                    detail: "PASSED",
                    deduction: 0,
                    status: .ok
                )
            )
        }

        snapshot.overallHealthTier = worstTier
        // The score must agree with the verdict: a "Needs attention" drive can't show 100.
        let tierCap: Int
        switch worstTier {
        case .ok, .unknown: tierCap = 100
        case .warning: tierCap = 89
        case .preFail: tierCap = 59
        case .failed: tierCap = 29
        }
        let uncappedScore = max(0, 100 - healthDeductions)
        let finalScore = min(tierCap, uncappedScore)
        if finalScore < uncappedScore {
            breakdown.append(
                HealthScoreBreakdownItem(
                    id: "severity_ceiling",
                    label: "Severity Ceiling (\(worstTier.shortBadge))",
                    detail: "Score capped at \(tierCap)/100 while status is \(worstTier.displayTitle.lowercased())",
                    deduction: uncappedScore - finalScore,
                    status: worstTier
                )
            )
        }
        snapshot.overallHealthRating = finalScore
        snapshot.thermalAndSpaceRating = max(10, min(100, thermalSpaceScore))
        snapshot.indicators = indicators
        snapshot.findings = findings
        snapshot.healthBreakdown = breakdown
    }

    /// Severity of an NVMe critical-warning bitmask (NVMe 1.4, Log Page 0x02 byte 0).
    public static func criticalWarningSeverity(_ bits: UInt8) -> HealthTier {
        if bits == 0 { return .ok }
        if bits & 0x04 != 0 || bits & 0x08 != 0 || bits & 0x20 != 0 { return .failed } // reliability degraded, read-only, PMR read-only
        if bits & 0x01 != 0 { return .preFail }                                       // spare below threshold
        return .warning                                                               // 0x02 temperature, 0x10 volatile backup
    }

    /// Spare-block severity. Standard drives use their own threshold (usually 10%). Apple-style
    /// controllers report a 99% threshold, so they are judged on the absolute spare value instead.
    public static func spareSeverity(spare: Int, threshold: Int) -> HealthTier {
        if threshold >= 90 {
            if spare < 50 { return .failed }
            if spare < 80 { return .preFail }
            if spare < threshold { return .warning }
            return .ok
        }
        if spare < threshold { return .failed }
        if spare <= threshold + 5 { return .preFail }
        if spare <= threshold + 20 { return .warning }
        return .ok
    }

    private static func deduction(for tier: HealthTier) -> Int {
        switch tier {
        case .failed: return 60
        case .preFail: return 35
        case .warning: return 12
        case .ok, .unknown: return 0
        }
    }

    private static func decodeCriticalWarningBits(_ bits: UInt8) -> String {
        var reasons: [String] = []
        if (bits & 0x01) != 0 { reasons.append("Available spare space has fallen below threshold") }
        if (bits & 0x02) != 0 { reasons.append("Temperature exceeded critical threshold") }
        if (bits & 0x04) != 0 { reasons.append("NVM subsystem reliability degraded due to media/internal errors") }
        if (bits & 0x08) != 0 { reasons.append("Media placed in read-only mode") }
        if (bits & 0x10) != 0 { reasons.append("Volatile memory backup device failed") }
        if (bits & 0x20) != 0 { reasons.append("Persistent memory region placed in read-only mode") }
        return reasons.isEmpty ? "Controller asserted non-zero critical warning bitmask." : reasons.joined(separator: "; ") + "."
    }
}
