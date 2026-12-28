import Foundation

public enum WriteRateBasis: String, CaseIterable, Identifiable, Sendable {
    case smartWearCurve = "SMART % Used Curve"
    case rollingSnapshotDelta = "Recent Snapshot Trend"
    case currentBootSession = "Current Boot Session"
    case lifetimeOwnershipAvg = "Lifetime Ownership Avg"

    public var id: String { rawValue }
}

public enum WriteIntensityLevel: String, Equatable, Sendable {
    case light = "Light"
    case normal = "Normal"
    case heavy = "Heavy"

    public var guidance: String {
        switch self {
        case .light: return "Very gentle on NAND flash (< 30 GB/day)."
        case .normal: return "Typical daily Mac workload (30–100 GB/day)."
        case .heavy: return "High write rate (> 100 GB/day) — check Activity & Swap."
        }
    }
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

    // Model A: SMART Rated-Wear Formula (`100 / %Used * YearsActive`)
    public let ratedTotalLifespanYears: Double?
    public let ratedRemainingYears: Double?
    public let estimatedRatedEndDate: Date?
    public let impliedRatedTBWBytes: UInt64?

    // Model B: Conservative Industry TBW Rating (~600 TBW per 1 TB capacity = 150 TBW for 256 GB)
    public let industryStandardTBWBytes: UInt64
    public let industryRemainingYears: Double

    // Model C: Extended Real-World Endurance Horizon
    public let enduranceCeilingTBWBytes: UInt64
    public let enduranceCeilingRemainingYears: Double

    // TBW Expectation & Workload Metrics
    public let knownSpecTBWBytes: UInt64?
    public let knownSpecLabel: String?
    public let expectedTBWBytes: UInt64
    public let expectedTBWSourceLabel: String
    public let remainingTBWBytes: UInt64
    public let tbwConsumedPercent: Double
    public let expectedRemainingYears: Double
    public let estimatedExpectedEndDate: Date
    public let totalDriveWrites: Double?
    public let dwpd: Double?
    public let readToWriteRatio: Double?
    public let writeIntensity: WriteIntensityLevel

    public let annualProjectedWriteBytes: UInt64
    /// True when "% used" is too coarse (under 5%) for the rated estimate to be more than a rough guide.
    public let ratedEstimateIsRough: Bool
    public let plainHeadline: String
    public let plainExplanation: String
}

public enum LifespanProjector {
    /// Minimum snapshot window before a measured trend replaces long-run averages.
    /// Shorter windows over-weight one busy afternoon (a 10-hour window was being scaled to 24 hours).
    public static let minimumTrendWindowHours: Double = 72
    /// Minimum uptime before the "since restart" rate is trusted (boot itself writes a lot).
    public static let minimumBootWindowDays: Double = 2
    private static let daysPerYear = 365.25

    /// Computes SSD lifespan from the drive's own wear counter plus a daily write rate, and explains which inputs were used.
    public static func project(
        snapshot: DriveSnapshot,
        historyForDisk: [DriveSnapshot] = [],
        runtime: SystemRuntimeSummary? = nil,
        userOwnedDaysOverride: Double? = nil,
        customDailyWriteGBOverride: Double? = nil,
        customRatedTBWOverrideTB: Double? = nil,
        now: Date = Date()
    ) -> LifespanProjection {
        // 1. How long this drive has been in use. Power-on hours exclude sleep, so poh/24 is a LOWER bound on age.
        let pohDays: Double? = snapshot.powerOnHours.flatMap { $0 > 0 ? Double($0) / 24.0 : nil }
        let (activeDays, activeSource, ageIsReliable): (Double, String, Bool) = {
            if let refDays = snapshot.referenceDaysActive, refDays > 0 {
                return (refDays, "calibration period (\(Int(refDays)) days)", true)
            }
            if let customDays = userOwnedDaysOverride, customDays >= 1 {
                return (customDays, "your Mac age setting (\(Int(customDays)) days)", true)
            }
            if snapshot.isInternal, let setup = runtime?.macSetupDate {
                let setupDays = max(1.0, now.timeIntervalSince(setup) / 86_400.0)
                if let poh = pohDays, poh > setupDays + 1 {
                    // More powered-on time than days since setup: macOS was erased/reinstalled (or the Mac
                    // was bought used), so the drive is older than the setup date. Power-on hours exclude
                    // sleep, so this is only a lower bound on age; a lifetime average from it overstates the pace.
                    return (poh, "at least \(Int(poh)) days (power-on hours; macOS was set up again \(Int(setupDays)) days ago)", false)
                }
                return (setupDays, "days since this Mac was set up (\(Int(setupDays)))", true)
            }
            if let poh = snapshot.powerOnHours, poh > 0 {
                // No calendar anchor: assume about 9.5 powered hours per day (estimate, labelled as such).
                let est = max(Double(poh) / 24.0, Double(poh) / 9.5)
                return (max(1.0, est), "estimated age from \(poh) power-on hours", false)
            }
            return (365.0, "default 1-year age (adjustable)", false)
        }()

        // 2. Daily write rates
        let lifetimeBytesPerDay: Double? = {
            guard let totalW = snapshot.totalBytesWritten, totalW > 0 else { return nil }
            return Double(totalW) / max(1.0, activeDays)
        }()

        let uptimeDays = runtime?.uptimeDays
        let bootBytesPerDay: Double? = {
            guard let days = uptimeDays, days > 0, snapshot.bootBytesWritten > 0 else { return nil }
            return Double(snapshot.bootBytesWritten) / days
        }()

        let (trendBytesPerDay, trendHours): (Double?, Double?) = computeSnapshotDeltaRate(
            current: snapshot,
            history: historyForDisk
        )

        // 3. Effective rate, most trustworthy first.
        let (effectiveBytesPerDay, basisLabel): (Double, String) = {
            if let overrideGB = customDailyWriteGBOverride, overrideGB > 0 {
                return (overrideGB * 1_000_000_000.0, "what-if setting (\(Int(overrideGB)) GB a day)")
            }
            if let trend = trendBytesPerDay, let hrs = trendHours, hrs >= minimumTrendWindowHours {
                return (trend, String(format: "measured over %.0f days of snapshots", hrs / 24.0))
            }
            if ageIsReliable, let life = lifetimeBytesPerDay {
                return (life, "lifetime average over \(activeSource)")
            }
            if let boot = bootBytesPerDay, let days = uptimeDays, days >= minimumBootWindowDays {
                return (boot, String(format: "since last restart (%.1f days)", days))
            }
            if let life = lifetimeBytesPerDay {
                return (life, "lifetime average, \(activeSource)")
            }
            if let boot = bootBytesPerDay {
                return (boot, "since last restart (short window)")
            }
            return (20_000_000_000.0, "typical Mac baseline (20 GB a day)")
        }()
        let perYear = max(1.0, effectiveBytesPerDay * daysPerYear)
        let annualWriteBytes = UInt64(min(Double(UInt64.max / 2), effectiveBytesPerDay * daysPerYear))

        // 4. Industry rating when the drive gives no usable wear data: ~600 TBW per TB (TLC class), min 150 TBW.
        let capBytes = max(snapshot.totalCapacityBytes, 256_000_000_000)
        let capTB = Double(capBytes) / 1_000_000_000_000.0
        let industryTBW = max(150.0, capTB * 600.0) * 1_000_000_000_000.0
        let alreadyWritten = Double(snapshot.totalBytesWritten ?? 0)

        // 5. Rated endurance implied by the drive's own "% used".
        //    "% used" is a whole number, so a reading of N means somewhere in [N, N+1). Use the midpoint N+0.5:
        //    at 1% the true value could be 1.0–1.99%, which is why small readings are flagged as rough.
        var impliedTBW: Double? = nil
        var ratedRemainingYears: Double? = nil
        var ratedTotalYears: Double? = nil
        var isRough = false

        if let pct = snapshot.percentageUsed {
            if alreadyWritten > 0 {
                if pct <= 0 {
                    // Under 1% used: the rating is at least 100x what has been written.
                    impliedTBW = max(industryTBW, alreadyWritten / 0.01)
                    isRough = true
                } else {
                    impliedTBW = alreadyWritten / ((Double(pct) + 0.5) / 100.0)
                    isRough = pct < 5
                }
                let remaining = max(0.0, impliedTBW! - alreadyWritten)
                ratedRemainingYears = remaining / perYear
            } else if pct > 0 {
                // No byte counter: scale by time instead.
                let yearsActive = activeDays / daysPerYear
                let total = (100.0 / (Double(pct) + 0.5)) * yearsActive
                ratedRemainingYears = max(0.0, total - yearsActive)
                isRough = pct < 5 || !ageIsReliable
            }
            if let rem = ratedRemainingYears {
                ratedTotalYears = activeDays / daysPerYear + rem
            }
        }
        let ratedEndDate = ratedRemainingYears.map { now.addingTimeInterval(min($0, 100.0) * daysPerYear * 86_400.0) }

        let industryRemainingYears = max(0.0, industryTBW - alreadyWritten) / perYear

        // 5b. Best-available Expected TBW Budget (Custom override -> Known Manufacturer Spec -> Reliable Drive-Implied -> Capacity TLC Class)
        let knownSpec = KnownSSDTBWCatalog.lookup(model: snapshot.model, capacityBytes: snapshot.totalCapacityBytes)
        let (expectedTBWDouble, expectedTBWSource): (Double, String) = {
            if let customTB = customRatedTBWOverrideTB, customTB > 0 {
                return (customTB * 1_000_000_000_000.0, "Custom rated TBW")
            }
            if let spec = knownSpec {
                return (Double(spec.ratedTBWBytes), "\(spec.familyName) (\(spec.matchedCapacityLabel) spec)")
            }
            if let imp = impliedTBW, !isRough {
                return (imp, "Drive-implied (\(snapshot.percentageUsed ?? 0)% wear)")
            }
            let capLabel = StorageFormatter.bytes(capBytes, decimals: 0)
            return (industryTBW, "Typical \(capLabel) TLC class")
        }()
        let remainingTBWDouble = max(0.0, expectedTBWDouble - alreadyWritten)
        let tbwConsumedPct = expectedTBWDouble > 0 ? min(999.0, (alreadyWritten / expectedTBWDouble) * 100.0) : 0.0
        let expectedRemainingYears = remainingTBWDouble / perYear
        let expectedEndDate = now.addingTimeInterval(min(expectedRemainingYears, 100.0) * daysPerYear * 86_400.0)

        let totalDriveWrites: Double? = (snapshot.totalCapacityBytes > 0 && alreadyWritten > 0)
            ? (alreadyWritten / Double(snapshot.totalCapacityBytes))
            : nil
        let dwpd: Double? = snapshot.totalCapacityBytes > 0
            ? (effectiveBytesPerDay / Double(snapshot.totalCapacityBytes))
            : nil
        let readToWriteRatio: Double? = {
            guard let r = snapshot.totalBytesRead, let w = snapshot.totalBytesWritten, r > 0, w > 0 else { return nil }
            return Double(r) / Double(w)
        }()
        let gbPerDay = effectiveBytesPerDay / 1_000_000_000.0
        let intensity: WriteIntensityLevel = gbPerDay < 30.0 ? .light : (gbPerDay < 100.0 ? .normal : .heavy)

        // 6. Real-world ceiling: drives usually outlast their rating. Scales realistically by capacity & never below 1.5x rated.
        let ratedForCeiling = max(impliedTBW ?? 0, expectedTBWDouble, industryTBW)
        let ceilingTBW = max(industryTBW * 3.0, ratedForCeiling * 1.5)
        let ceilingRemainingYears = max(0.0, ceilingTBW - alreadyWritten) / perYear

        // 7. Plain summary
        let primaryYears = (customRatedTBWOverrideTB != nil)
            ? expectedRemainingYears
            : (ratedRemainingYears ?? expectedRemainingYears)
        let pace = StorageFormatter.gbPerDay(fromBytesPerDay: effectiveBytesPerDay)
        let headline: String
        let explanation: String
        if let pct = snapshot.percentageUsed, pct >= 100 {
            headline = "Rated wear passed (\(pct)% used)"
            explanation = "The drive has passed its manufacturer wear rating. Drives often keep working well beyond it; at \(pace) the rough real-world ceiling is \(StorageFormatter.years(ceilingRemainingYears)) away. Keep backups current."
        } else {
            headline = "About \(StorageFormatter.years(primaryYears)) until rated wear-out at \(pace)"
            let basis = impliedTBW != nil
                ? "the drive's own wear counter (\(snapshot.percentageUsed ?? 0)% used\(isRough ? ", a rough reading" : ""))"
                : "a typical rating for this capacity (the drive does not report wear)"
            explanation = "Based on \(basis) and a write rate of \(pace) (\(basisLabel)). Rated wear-out: \(StorageFormatter.years(primaryYears)). Rough real-world ceiling: \(StorageFormatter.years(ceilingRemainingYears))."
        }

        func u64(_ d: Double) -> UInt64 { UInt64(min(Double(UInt64.max / 2), max(0, d))) }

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
            impliedRatedTBWBytes: impliedTBW.map(u64),
            industryStandardTBWBytes: u64(industryTBW),
            industryRemainingYears: industryRemainingYears,
            enduranceCeilingTBWBytes: u64(ceilingTBW),
            enduranceCeilingRemainingYears: ceilingRemainingYears,
            knownSpecTBWBytes: knownSpec?.ratedTBWBytes,
            knownSpecLabel: knownSpec.map { "\($0.familyName) (\($0.matchedCapacityLabel))" },
            expectedTBWBytes: u64(expectedTBWDouble),
            expectedTBWSourceLabel: expectedTBWSource,
            remainingTBWBytes: u64(remainingTBWDouble),
            tbwConsumedPercent: tbwConsumedPct,
            expectedRemainingYears: expectedRemainingYears,
            estimatedExpectedEndDate: expectedEndDate,
            totalDriveWrites: totalDriveWrites,
            dwpd: dwpd,
            readToWriteRatio: readToWriteRatio,
            writeIntensity: intensity,
            annualProjectedWriteBytes: annualWriteBytes,
            ratedEstimateIsRough: isRough,
            plainHeadline: headline,
            plainExplanation: explanation
        )
    }

    /// Write rate between the oldest snapshot of the last 30 days and now (same physical drive only).
    static func computeSnapshotDeltaRate(
        current: DriveSnapshot,
        history: [DriveSnapshot]
    ) -> (Double?, Double?) {
        guard let curWritten = current.totalBytesWritten else { return (nil, nil) }
        let windowStart = current.capturedAt.addingTimeInterval(-30 * 86_400)
        let sorted = history
            .filter {
                $0.diskIdentity == current.diskIdentity
                    && $0.totalBytesWritten != nil
                    && $0.capturedAt >= windowStart
                    && $0.capturedAt < current.capturedAt
            }
            .sorted { $0.capturedAt < $1.capturedAt }

        guard let baseline = sorted.first, let baseWritten = baseline.totalBytesWritten else {
            return (nil, nil)
        }
        let dtSeconds = current.capturedAt.timeIntervalSince(baseline.capturedAt)
        // Counter went backwards = different drive or reset: no trend.
        guard dtSeconds >= 3600, curWritten >= baseWritten else {
            return (nil, nil)
        }
        let bytesPerDay = (Double(curWritten - baseWritten) / dtSeconds) * 86_400.0
        return (bytesPerDay, dtSeconds / 3600.0)
    }
}
