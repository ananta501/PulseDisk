import Foundation

public enum DiagnosticReportFormatter {
    public static func makeMarkdownReport(
        snapshot: DriveSnapshot,
        projection: LifespanProjection,
        runtime: SystemRuntimeSummary?,
        topWriters: [ProcessWriteSummary],
        redactSerial: Bool = true
    ) -> String {
        let iso = ISO8601DateFormatter()
        var lines: [String] = []
        lines.append("# PulseDisk v\(PulseDiskVersion.current) — S.M.A.R.T. & Lifespan Diagnostic Report")
        lines.append("")
        lines.append("- **Drive**: \(snapshot.model) (`\(snapshot.bsdName)`)")
        lines.append("- **Volume**: \(snapshot.volumeName)")
        lines.append("- **Serial**: `\(snapshot.redactedSerial(hideSerial: redactSerial))`")
        lines.append("- **Firmware / Bus**: `\(snapshot.firmware.isEmpty ? "N/A" : snapshot.firmware)` · \(snapshot.interconnect)")
        lines.append("- **Telemetry Source**: \(snapshot.source.badgeTitle) (\(snapshot.completeness.displayTitle))")
        lines.append("- **Captured At**: \(iso.string(from: snapshot.capturedAt))")
        lines.append("")
        lines.append("## Key Health Ratings")
        let healthScoreText = snapshot.overallHealthTier == .unknown ? "N/A" : "\(snapshot.overallHealthRating)%"
        lines.append("- **Overall Health Status**: **\(snapshot.overallHealthTier.displayTitle)** (\(healthScoreText))")
        if let lifeLeft = snapshot.ssdLifetimeLeftPercent {
            lines.append("- **SSD Lifetime Left**: **\(lifeLeft)%** (`\(snapshot.lifetimeLevel.displayTitle)`)")
        } else {
            lines.append("- **SSD Lifetime Left**: N/A (Wear % not exposed)")
        }
        if snapshot.hasKnownFreeSpace {
            lines.append("- **Thermal & Space Headroom**: **\(snapshot.thermalAndSpaceRating)%** (\(String(format: "%.1f%%", snapshot.freeSpacePercent)) free of \(StorageFormatter.bytes(snapshot.volumeCapacityBytes ?? snapshot.totalCapacityBytes)))")
        } else {
            lines.append("- **Thermal & Space Headroom**: Not mounted (\(StorageFormatter.bytes(snapshot.totalCapacityBytes)) physical capacity)")
        }
        if let breakdown = snapshot.healthBreakdown, !breakdown.isEmpty {
            lines.append("- **Health Score Breakdown**: " + breakdown.map { "\($0.label): \($0.deduction == 0 ? "0" : "-\($0.deduction)") pts (\($0.detail))" }.joined(separator: " | "))
        }
        if let dual = snapshot.dualSourceVerification, dual != .singleSource {
            lines.append("- **Dual-Source Verification**: \(dual == .verified ? "Verified (Apple IOKit & smartctl agree)" : (snapshot.dualSourceMismatchDetail ?? "Mismatch"))")
        }
        lines.append("")
        lines.append("## SSD Lifespan & TBW Expectations")
        if snapshot.percentageUsed == nil && snapshot.totalBytesWritten == nil {
            lines.append("- **Status**: S.M.A.R.T. wear and lifetime write counters are not exposed by this drive or USB bridge.")
        } else {
            lines.append("- **Headline**: \(projection.plainHeadline)")
            lines.append("- **Expected Rated TBW**: \(StorageFormatter.bytes(projection.expectedTBWBytes, decimals: 0)) (\(projection.expectedTBWSourceLabel))")
            lines.append("- **Remaining TBW Budget**: \(StorageFormatter.bytes(projection.remainingTBWBytes, decimals: 1)) (\(String(format: "%.1f%%", projection.tbwConsumedPercent)) consumed · ~\(StorageFormatter.years(projection.expectedRemainingYears)) remaining)")
            if let imp = projection.impliedRatedTBWBytes {
                lines.append("- **Drive-Implied Rated TBW**: \(StorageFormatter.bytes(imp, decimals: 1))\(projection.ratedEstimateIsRough ? " (rough estimate — under 5% wear)" : "")")
            }
            lines.append("- **Effective Daily Write Rate**: \(StorageFormatter.gbPerDay(fromBytesPerDay: projection.effectiveBytesPerDay)) · \(projection.writeIntensity.rawValue)\(projection.dwpd.map { String(format: " · %.2f DWPD", $0) } ?? "") (\(projection.effectiveBasisLabel))")
            if let dw = projection.totalDriveWrites {
                let rwPart = projection.readToWriteRatio.map { String(format: " · %.1f:1 Read/Write ratio", $0) } ?? ""
                lines.append("- **Lifetime Drive Write Cycles**: \(String(format: "%.1f×", dw)) capacity\(rwPart)")
            }
            if let lifeBPD = projection.lifetimeBytesPerDay {
                lines.append("- **Lifetime Average Write Rate**: \(StorageFormatter.gbPerDay(fromBytesPerDay: lifeBPD)) (\(projection.activeDaysSourceLabel))")
            }
            if let bootBPD = projection.bootSessionBytesPerDay {
                lines.append("- **Current Boot Session Rate**: \(StorageFormatter.gbPerDay(fromBytesPerDay: bootBPD))")
            }
            lines.append("- **Projected Annual Writes**: \(StorageFormatter.bytes(projection.annualProjectedWriteBytes))/year")
            if let ratedRem = projection.ratedRemainingYears {
                lines.append("- **Time to 100% Rated Wear**: \(StorageFormatter.years(ratedRem))")
            }
            lines.append("- **Time to Real-World Endurance Ceiling**: \(StorageFormatter.years(projection.enduranceCeilingRemainingYears)) (\(StorageFormatter.bytes(projection.enduranceCeilingTBWBytes, decimals: 1)))")
        }
        lines.append("")

        if !snapshot.indicators.isEmpty {
            lines.append("## S.M.A.R.T. Health Indicators")
            lines.append("| Indicator | Value | Health | Status |")
            lines.append("|---|---|---|---|")
            for ind in snapshot.indicators {
                lines.append("| \(ind.name) | \(ind.formattedValue) | \(ind.healthScore)% | \(ind.status.shortBadge) |")
            }
            lines.append("")
        }

        if let rt = runtime {
            lines.append("## Apple Silicon & macOS Session Context")
            lines.append("- **Apple Silicon SoC**: \(rt.chipBrand) (\(rt.cpuCoreCount) cores)\(rt.macOSVersion.isEmpty ? "" : " · macOS \(rt.macOSVersion)")")
            lines.append("- **Built-In Collector**: \(rt.isEmbeddedSmartctl ? "Embedded smartmontools 7.5 + Apple IOKit" : "Apple IOKit + System smartctl")")
            lines.append("- **Time Since Boot**: \(rt.formattedUptime)")
            lines.append("- **Unified RAM**: \(StorageFormatter.bytes(rt.physicalRAMBytes, decimals: 0))")
            lines.append("- **Swap Used**: \(StorageFormatter.bytes(rt.swapUsedBytes)) (Total Swap: \(StorageFormatter.bytes(rt.swapTotalBytes)))")
            lines.append("")
        }

        if !topWriters.isEmpty {
            lines.append("## Top Disk Writers (Current Boot Session)")
            for proc in topWriters.prefix(8) {
                lines.append("- **\(proc.processName)** (PID \(proc.pid)): \(StorageFormatter.bytes(proc.bytesWritten)) written · \(StorageFormatter.bytes(proc.bytesRead)) read")
            }
            lines.append("")
        }

        lines.append("_Generated locally by PulseDisk v\(PulseDiskVersion.current) (100% Free Open-Source macOS SSD Diagnostics)._")
        return lines.joined(separator: "\n")
    }
}
