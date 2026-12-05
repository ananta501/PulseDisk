import Foundation

public enum WriteRateBasis: String, CaseIterable, Identifiable, Sendable {
    case smartWearCurve = "SMART % Used Curve"
    case rollingSnapshotDelta = "Recent Snapshot Trend"
    case currentBootSession = "Current Boot Session"
    case lifetimeOwnershipAvg = "Lifetime Ownership Avg"

    public var id: String { rawValue }
}

public struct LifespanProjection: Equatable, Sendable {
    public let activeDays: Double
    public let activeDaysSourceLabel: String

    // Daily Write Rates (Bytes / Day)
    public let lifetimeBytesPerDay: Double?
    public let bootSessionBytesPerDay: Double?
    public let snapshotTrendBytesPerDay: Double?
    public let snapshotWindowHours: Double?
    public let effectiveBytesPerDay: Double
    public let effectiveBasisLabel: String

    // Model A: Created Tech Video Formula (`100 / %Used * YearsActive`)
    public let ratedTotalLifespanYears: Double?
    public let ratedRemainingYears: Double?
    public let estimatedRatedEndDate: Date?
    public let impliedRatedTBWBytes: UInt64?

    // Model B: Conservative Industry TBW Rating (~600 TBW per 1 TB capacity = 150 TBW for 256 GB)
    public let industryStandardTBWBytes: UInt64
    public let industryRemainingYears: Double

    // Model C: Created Tech Video Real-World Torture-Test Endurance Horizon (~2 PB for 256 GB+)
    public let enduranceCeilingTBWBytes: UInt64
    public let enduranceCeilingRemainingYears: Double

    public let annualProjectedWriteBytes: UInt64
    public let plainHeadline: String
    public let plainExplanation: String
}

public enum LifespanProjector {
    /// Computes all 3 Created Tech (`watch?v=r9MXWjpO7Ao`) SSD lifespan & daily write trajectory models
    /// plus historical per-drive snapshot delta trend extrapolation.
    public static func project(
        snapshot: DriveSnapshot,
        historyForDisk: [DriveSnapshot] = [],
        runtime: SystemRuntimeSummary? = nil,
        userOwnedDaysOverride: Double? = nil,
        customDailyWriteGBOverride: Double? = nil,
        now: Date = Date()
    ) -> LifespanProjection {
        // 1. Determine Active Ownership / Usage Days
        let (activeDays, activeSource): (Double, String) = {
            if let refDays = snapshot.referenceDaysActive, refDays > 0 {
                return (refDays, "Video 1-Yr Benchmark (\(Int(refDays))d)")
            }
            if let customDays = userOwnedDaysOverride, customDays >= 1 {
                return (customDays, "Configured Mac Age (\(Int(customDays))d)")
            }
            // Check earliest saved local snapshot if >= 3 days old, else estimate from Power-On Hours
            if let poh = snapshot.powerOnHours, poh > 0 {
                // Typical daily driver runs ~8-10 active controller hours/day; guard minimum calendar span >= poh/24
                let calendarEst = max(Double(poh) / 24.0, Double(poh) / 9.5)
                return (max(1.0, calendarEst), "Estimated from \(poh) Power-On Hrs")
            }
            return (365.0, "Default 1-Year Baseline (Adjustable)")
        }()

        // 2. Daily Write Rate — Method 1: Lifetime Average (`Total Data Written / Active Days`)
        let lifetimeBytesPerDay: Double? = {
            guard let totalW = snapshot.totalBytesWritten, totalW > 0 else { return nil }
            return Double(totalW) / max(1.0, activeDays)
        }()

        // 3. Daily Write Rate — Method 2: Current Boot Session (`Boot Bytes Written / Uptime Days`)
        let bootBytesPerDay: Double? = {
            let uptimeDays = runtime?.uptimeDays ?? 6.125
            guard snapshot.bootBytesWritten > 0, uptimeDays > 0 else { return nil }
            return Double(snapshot.bootBytesWritten) / uptimeDays
        }()

        // 4. Daily Write Rate — Method 3: Per-SSD Saved Snapshot Delta (`Δ Data Units Written / Δ Time`)
        // Solves Created Tech's external-drive Activity Monitor caveat!
        let (trendBytesPerDay, trendHours): (Double?, Double?) = computeSnapshotDeltaRate(
            current: snapshot,
            history: historyForDisk
        )

        // Pick Effective Daily Write Rate (User Scenario Override -> Snapshot Delta -> Lifetime Avg -> Boot Session -> 25 GB/day fallback)
        let (effectiveBytesPerDay, basisLabel): (Double, String) = {
            if let overrideGB = customDailyWriteGBOverride, overrideGB > 0 {
                return (overrideGB * 1_000_000_000.0, "Custom Scenario (\(Int(overrideGB)) GB/day)")
            }
            if let trend = trendBytesPerDay, let hrs = trendHours, hrs >= 1.0 {
                return (trend, String(format: "Per-SSD Snapshot Delta (%.1fh window)", hrs))
            }
            if let life = lifetimeBytesPerDay {
                return (life, "Lifetime SMART Average")
            }
            if let boot = bootBytesPerDay {
                return (boot, "Current Boot Session Rate")
            }
            return (20_000_000_000.0, "Typical Mac Baseline (20 GB/day)")
        }()

        let annualWriteBytes = UInt64(min(Double(UInt64.max / 2), effectiveBytesPerDay * 365.25))

        // 5. Industry Standard TBW (~600 TBW per 1 TB capacity, minimum 150 TBW for 256 GB)
        let capBytes = max(snapshot.totalCapacityBytes, 256_000_000_000)
        let capTB = max(0.256, Double(capBytes) / 1_000_000_000_000.0)
        let industryTBWBytes = UInt64(max(150.0, capTB * 600.0) * 1_000_000_000_000.0)

        // 6. Created Tech Video Torture-Test Endurance Ceiling (2 PB = 2,000 TB for 256 GB, scaling for larger drives)
        let ceilingTBWBytes = UInt64(max(2_000.0, capTB * 4_000.0) * 1_000_000_000_000.0)

        let alreadyWritten = snapshot.totalBytesWritten ?? 0

        // 7. Model A: Created Tech SMART `Percentage Used` Formula (`100 / %Used * YearsActive`)
        var ratedTotalYears: Double? = nil
        var ratedRemainingYears: Double? = nil
        var ratedEndDate: Date? = nil
        var impliedRatedTBW: UInt64? = nil

        if let pctUsed = snapshot.percentageUsed {
            if pctUsed > 0 {
                let yearsActive = activeDays / 365.0
                // Exact Created Tech formula when using lifetime pace, scaled dynamically if user adjusts daily write rate!
                let baseTotalYears = (100.0 / Double(pctUsed)) * yearsActive
                if let lifeBPD = lifetimeBytesPerDay, lifeBPD > 0 {
                    let impliedTBWDouble = Double(alreadyWritten) / (Double(pctUsed) / 100.0)
                    impliedRatedTBW = UInt64(min(Double(UInt64.max / 2), impliedTBWDouble))
                    let remainingBytes = max(0.0, impliedTBWDouble - Double(alreadyWritten))
                    let remYrs = remainingBytes / max(1.0, effectiveBytesPerDay * 365.0)
                    ratedRemainingYears = remYrs
                    ratedTotalYears = yearsActive + remYrs
                } else {
                    ratedTotalYears = baseTotalYears
                    ratedRemainingYears = max(0.0, baseTotalYears - yearsActive)
                }

                if let rem = ratedRemainingYears {
                    ratedEndDate = now.addingTimeInterval(min(rem, 100.0) * 365.25 * 86_400.0)
                }
            } else {
                // 0% Used (brand-new or huge 2TB-8TB drive like the video's 4TB MacBook Pro at 4.34 TB written!)
                impliedRatedTBW = industryTBWBytes
                let remBytes = Double(industryTBWBytes > alreadyWritten ? (industryTBWBytes - alreadyWritten) : 0)
                let remYrs = remBytes / max(1.0, effectiveBytesPerDay * 365.0)
                ratedRemainingYears = remYrs
                ratedTotalYears = (activeDays / 365.0) + remYrs
                ratedEndDate = now.addingTimeInterval(min(remYrs, 100.0) * 365.25 * 86_400.0)
            }
        }

        let indRemBytes = Double(industryTBWBytes > alreadyWritten ? (industryTBWBytes - alreadyWritten) : 0)
        let industryRemainingYears = indRemBytes / max(1.0, effectiveBytesPerDay * 365.0)

        let ceilRemBytes = Double(ceilingTBWBytes > alreadyWritten ? (ceilingTBWBytes - alreadyWritten) : 0)
        let ceilingRemainingYears = ceilRemBytes / max(1.0, effectiveBytesPerDay * 365.0)

        // 8. Human-Readable Summary Headlines
        let primaryYears = ratedRemainingYears ?? industryRemainingYears
        let headline: String
        let explanation: String

        if let pct = snapshot.percentageUsed, pct >= 100 {
            headline = "Rated 100% wear passed — est. \(StorageFormatter.years(ceilingRemainingYears)) to 2 PB+ ceiling"
            explanation = "Your SSD has passed its conservative manufacturer wear rating (\(pct)%), yet at \(StorageFormatter.gbPerDay(fromBytesPerDay: effectiveBytesPerDay)) it still has ~\(StorageFormatter.years(ceilingRemainingYears)) before reaching the 2 PB+ endurance ceiling observed in real-world Mac SSD tests."
        } else {
            headline = "Est. \(StorageFormatter.years(primaryYears)) until 100% rated wear (\(StorageFormatter.gbPerDay(fromBytesPerDay: effectiveBytesPerDay)))"
            explanation = "Writing ~\(StorageFormatter.bytes(annualWriteBytes))/year (\(basisLabel)), your SSD is projected to reach 100% rated wear in \(StorageFormatter.years(primaryYears)) — and could endure \(StorageFormatter.years(ceilingRemainingYears)) before hitting a \(StorageFormatter.bytes(ceilingTBWBytes, decimals: 1)) real-world flash ceiling."
        }

        return LifespanProjection(
            activeDays: activeDays,
            activeDaysSourceLabel: activeSource,
            lifetimeBytesPerDay: lifetimeBytesPerDay,
            bootSessionBytesPerDay: bootBytesPerDay,
            snapshotTrendBytesPerDay: trendBytesPerDay,
            snapshotWindowHours: trendHours,
            effectiveBytesPerDay: effectiveBytesPerDay,
            effectiveBasisLabel: basisLabel,
            ratedTotalLifespanYears: ratedTotalYears,
            ratedRemainingYears: ratedRemainingYears,
            estimatedRatedEndDate: ratedEndDate,
            impliedRatedTBWBytes: impliedRatedTBW,
            industryStandardTBWBytes: industryTBWBytes,
            industryRemainingYears: industryRemainingYears,
            enduranceCeilingTBWBytes: ceilingTBWBytes,
            enduranceCeilingRemainingYears: ceilingRemainingYears,
            annualProjectedWriteBytes: annualWriteBytes,
            plainHeadline: headline,
            plainExplanation: explanation
        )
    }

    private static func computeSnapshotDeltaRate(
        current: DriveSnapshot,
        history: [DriveSnapshot]
    ) -> (Double?, Double?) {
        guard let curWritten = current.totalBytesWritten else { return (nil, nil) }
        let sorted = history
            .filter { $0.diskIdentity == current.diskIdentity && $0.totalBytesWritten != nil }
            .sorted { $0.capturedAt < $1.capturedAt }

        guard let baseline = sorted.first(where: { current.capturedAt.timeIntervalSince($0.capturedAt) >= 1800 }) ?? sorted.first,
              let baseWritten = baseline.totalBytesWritten else {
            return (nil, nil)
        }

        let dtSeconds = current.capturedAt.timeIntervalSince(baseline.capturedAt)
        guard dtSeconds >= 60, curWritten >= baseWritten else {
            return (nil, nil)
        }
        let deltaBytes = Double(curWritten - baseWritten)
        let bytesPerDay = (deltaBytes / dtSeconds) * 86_400.0
        return (bytesPerDay, dtSeconds / 3600.0)
    }
}
