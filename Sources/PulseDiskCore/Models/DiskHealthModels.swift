import Foundation

// MARK: - Frozen Storage-Contract Enums (Decoupled from Display Copy)

public enum HealthTier: String, Codable, CaseIterable, Sendable {
    case ok = "ok"
    case warning = "warning"
    case preFail = "pre_fail"
    case failed = "failed"
    case unknown = "unknown"

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "unknown"
        self = HealthTier(rawValue: raw) ?? .unknown
    }

    public var displayTitle: String {
        switch self {
        case .ok: return "OK (Verified)"
        case .warning: return "Warning"
        case .preFail: return "Failing (Pre-Fail)"
        case .failed: return "Failed"
        case .unknown: return "Limited Telemetry"
        }
    }

    public var shortBadge: String {
        switch self {
        case .ok: return "HEALTHY"
        case .warning: return "WARNING"
        case .preFail: return "PRE-FAIL"
        case .failed: return "FAILED"
        case .unknown: return "BASIC"
        }
    }
}

public enum LifetimeLevel: String, Codable, CaseIterable, Sendable {
    case good = "good"
    case average = "average"
    case low = "low"
    case bad = "bad"
    case unknown = "unknown"

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "unknown"
        self = LifetimeLevel(rawValue: raw) ?? .unknown
    }

    public var displayTitle: String {
        switch self {
        case .good: return "GOOD"
        case .average: return "AVERAGE"
        case .low: return "LOW"
        case .bad: return "CRITICAL"
        case .unknown: return "N/A"
        }
    }

    public var plainSummary: String {
        switch self {
        case .good: return "Wear level is low; abundant flash endurance remaining."
        case .average: return "Moderate wear; normal mid-life SSD progression."
        case .low: return "High wear; monitor spare blocks and keep backups fresh."
        case .bad: return "Rated endurance reached or exceeded; maintain active backups."
        case .unknown: return "Wear percentage is not exposed by this drive or enclosure."
        }
    }
}

public enum TelemetryCompleteness: String, Codable, CaseIterable, Sendable {
    case fullSMART = "full_smart"
    case partialSMART = "partial_smart"
    case basicOSOnly = "basic_os_only"
    case usbBridgeBlocked = "usb_bridge_blocked"
    case referenceProfile = "reference_profile"

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "basic_os_only"
        self = TelemetryCompleteness(rawValue: raw) ?? .basicOSOnly
    }

    public var displayTitle: String {
        switch self {
        case .fullSMART: return "Full S.M.A.R.T. Telemetry"
        case .partialSMART: return "Core S.M.A.R.T. (Supplemental Logs Omitted)"
        case .basicOSOnly: return "macOS Volume & I/O Telemetry Only"
        case .usbBridgeBlocked: return "USB Bridge Blocks S.M.A.R.T. Pass-Through"
        case .referenceProfile: return "Reference Benchmark Profile"
        }
    }
}

public enum CollectorSource: String, Codable, CaseIterable, Sendable {
    case smartctlJSON = "smartctl_json"
    case appleIOKitNVMe = "apple_iokit_nvme"
    case dualVerified = "dual_verified"
    case smartctlPasted = "smartctl_pasted"
    case macOSFallback = "macos_fallback"
    case referenceSample = "reference_sample"

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "macos_fallback"
        self = CollectorSource(rawValue: raw) ?? .macOSFallback
    }

    public var badgeTitle: String {
        switch self {
        case .smartctlJSON: return "smartmontools JSON"
        case .appleIOKitNVMe: return "Apple IOKit NVMe"
        case .dualVerified: return "smartctl + IOKit Verified"
        case .smartctlPasted: return "Decoded smartctl Report"
        case .macOSFallback: return "macOS Read-Only I/O"
        case .referenceSample: return "Reference Profile"
        }
    }
}

public enum DriveProtocolKind: String, Codable, CaseIterable, Sendable {
    case nvme = "nvme"
    case ata = "ata"
    case usbBridge = "usb_bridge"
    case virtualOrUnknown = "unknown"

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "unknown"
        self = DriveProtocolKind(rawValue: raw) ?? .virtualOrUnknown
    }

    public var displayTitle: String {
        switch self {
        case .nvme: return "NVMe / Apple Fabric"
        case .ata: return "SATA / ATA"
        case .usbBridge: return "External USB Bridge"
        case .virtualOrUnknown: return "Storage Media"
        }
    }
}

public enum IndicatorCategory: String, Codable, CaseIterable, Sendable {
    case wearAndEndurance = "wear_endurance"
    case preFailSafety = "prefail_safety"
    case workloadTraffic = "workload_traffic"
    case thermalAndPower = "thermal_power"

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "workload_traffic"
        self = IndicatorCategory(rawValue: raw) ?? .workloadTraffic
    }

    public var displayTitle: String {
        switch self {
        case .wearAndEndurance: return "Endurance & Wear"
        case .preFailSafety: return "Pre-Fail & Integrity"
        case .workloadTraffic: return "Lifetime Read / Write Traffic"
        case .thermalAndPower: return "Thermal & Power History"
        }
    }
}

// MARK: - Individual SMART Health Indicator

public struct SMARTIndicator: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var formattedValue: String
    public var rawNumericValue: UInt64?
    public var healthScore: Int // 0...100 proximity health bar
    public var status: HealthTier
    public var category: IndicatorCategory
    public var isPreFailCritical: Bool
    public var deltaText: String?
    public var plainExplanation: String
    public var technicalNote: String?
    public var recommendation: String

    public init(
        id: String,
        name: String,
        formattedValue: String,
        rawNumericValue: UInt64? = nil,
        healthScore: Int = 100,
        status: HealthTier = .ok,
        category: IndicatorCategory,
        isPreFailCritical: Bool = false,
        deltaText: String? = nil,
        plainExplanation: String,
        technicalNote: String? = nil,
        recommendation: String = "No action needed."
    ) {
        self.id = id
        self.name = name
        self.formattedValue = formattedValue
        self.rawNumericValue = rawNumericValue
        self.healthScore = max(0, min(100, healthScore))
        self.status = status
        self.category = category
        self.isPreFailCritical = isPreFailCritical
        self.deltaText = deltaText
        self.plainExplanation = plainExplanation
        self.technicalNote = technicalNote
        self.recommendation = recommendation
    }
}

// MARK: - Health Score Breakdown & Dual-Source Verification

public struct HealthScoreBreakdownItem: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var label: String
    public var detail: String
    public var deduction: Int
    public var status: HealthTier

    public init(id: String, label: String, detail: String, deduction: Int, status: HealthTier) {
        self.id = id
        self.label = label
        self.detail = detail
        self.deduction = max(0, deduction)
        self.status = status
    }
}

public enum DualSourceVerificationStatus: String, Codable, Equatable, Sendable {
    case verified = "verified"
    case singleSource = "single_source"
    case mismatch = "mismatch"

    public init(from decoder: Decoder) throws {
        let raw = (try? decoder.singleValueContainer().decode(String.self)) ?? "single_source"
        self = DualSourceVerificationStatus(rawValue: raw) ?? .singleSource
    }
}

// MARK: - Diagnostic Finding (Actionable Health Guidance)

public struct DiagnosticFinding: Identifiable, Codable, Equatable, Sendable {
    public var id: String
    public var severity: HealthTier
    public var title: String
    public var detail: String
    public var actionStep: String

    public init(id: String, severity: HealthTier, title: String, detail: String, actionStep: String) {
        self.id = id
        self.severity = severity
        self.title = title
        self.detail = detail
        self.actionStep = actionStep
    }
}

// MARK: - Drive Snapshot (Persisted Local History Record)

public struct DriveSnapshot: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var diskIdentity: String
    public var bsdName: String
    public var volumeName: String
    public var model: String
    public var serialNumber: String
    public var firmware: String
    public var interconnect: String
    public var protocolKind: DriveProtocolKind
    public var isInternal: Bool
    public var isReferenceProfile: Bool
    public var referenceDaysActive: Double?

    public var capturedAt: Date
    public var source: CollectorSource
    public var completeness: TelemetryCompleteness

    // Capacity & APFS Free Space
    public var totalCapacityBytes: UInt64
    public var availableCapacityBytes: UInt64

    // Boot-Session Kernel Driver Counters
    public var bootBytesRead: UInt64
    public var bootBytesWritten: UInt64

    // Core NVMe / SMART Telemetry
    public var smartOverallPassed: Bool?
    public var criticalWarningBits: UInt8?
    public var temperatureCelsius: Int?
    public var availableSparePercent: Int?
    public var availableSpareThresholdPercent: Int?
    public var percentageUsed: Int?

    public var totalBytesRead: UInt64?
    public var totalBytesWritten: UInt64?
    public var hostReadCommands: UInt64?
    public var hostWriteCommands: UInt64?
    public var powerOnHours: UInt64?
    public var powerCycles: UInt64?
    public var unsafeShutdowns: UInt64?
    public var mediaAndIntegrityErrors: UInt64?
    public var errorLogEntries: UInt64?
    public var crcErrorCount: UInt64?
    public var reallocatedSectors: UInt64?

    // SATA failure predictors (Backblaze-strongest) & vendor-threshold failures
    public var reportedUncorrectable: UInt64?
    public var pendingSectors: UInt64?
    public var offlineUncorrectable: UInt64?
    public var failingAttributes: [String]?

    // Volume mapping: the mounted volume that actually lives on THIS physical disk.
    // `freeSpaceKnown == false` means no mounted volume (never invent free space).
    public var freeSpaceKnown: Bool?
    public var volumeCapacityBytes: UInt64?
    public var mountPath: String?

    // Evaluated Ratings
    public var overallHealthTier: HealthTier
    public var overallHealthRating: Int
    public var ssdLifetimeLeftPercent: Int?
    public var lifetimeLevel: LifetimeLevel
    public var thermalAndSpaceRating: Int
    public var dualSourceVerification: DualSourceVerificationStatus?
    public var dualSourceMismatchDetail: String?

    public var indicators: [SMARTIndicator]
    public var findings: [DiagnosticFinding]
    public var healthBreakdown: [HealthScoreBreakdownItem]?

    public init(
        id: UUID = UUID(),
        diskIdentity: String,
        bsdName: String,
        volumeName: String,
        model: String,
        serialNumber: String,
        firmware: String,
        interconnect: String,
        protocolKind: DriveProtocolKind,
        isInternal: Bool,
        isReferenceProfile: Bool = false,
        referenceDaysActive: Double? = nil,
        capturedAt: Date = Date(),
        source: CollectorSource,
        completeness: TelemetryCompleteness,
        totalCapacityBytes: UInt64,
        availableCapacityBytes: UInt64,
        bootBytesRead: UInt64 = 0,
        bootBytesWritten: UInt64 = 0,
        smartOverallPassed: Bool? = nil,
        criticalWarningBits: UInt8? = nil,
        temperatureCelsius: Int? = nil,
        availableSparePercent: Int? = nil,
        availableSpareThresholdPercent: Int? = nil,
        percentageUsed: Int? = nil,
        totalBytesRead: UInt64? = nil,
        totalBytesWritten: UInt64? = nil,
        hostReadCommands: UInt64? = nil,
        hostWriteCommands: UInt64? = nil,
        powerOnHours: UInt64? = nil,
        powerCycles: UInt64? = nil,
        unsafeShutdowns: UInt64? = nil,
        mediaAndIntegrityErrors: UInt64? = nil,
        errorLogEntries: UInt64? = nil,
        crcErrorCount: UInt64? = nil,
        reallocatedSectors: UInt64? = nil,
        reportedUncorrectable: UInt64? = nil,
        pendingSectors: UInt64? = nil,
        offlineUncorrectable: UInt64? = nil,
        failingAttributes: [String]? = nil,
        freeSpaceKnown: Bool? = nil,
        volumeCapacityBytes: UInt64? = nil,
        mountPath: String? = nil,
        overallHealthTier: HealthTier = .unknown,
        overallHealthRating: Int = 100,
        ssdLifetimeLeftPercent: Int? = nil,
        lifetimeLevel: LifetimeLevel = .unknown,
        thermalAndSpaceRating: Int = 100,
        dualSourceVerification: DualSourceVerificationStatus? = nil,
        dualSourceMismatchDetail: String? = nil,
        indicators: [SMARTIndicator] = [],
        findings: [DiagnosticFinding] = [],
        healthBreakdown: [HealthScoreBreakdownItem]? = nil
    ) {
        self.id = id
        self.diskIdentity = diskIdentity
        self.bsdName = bsdName
        self.volumeName = volumeName
        self.model = model
        self.serialNumber = serialNumber
        self.firmware = firmware
        self.interconnect = interconnect
        self.protocolKind = protocolKind
        self.isInternal = isInternal
        self.isReferenceProfile = isReferenceProfile
        self.referenceDaysActive = referenceDaysActive
        self.capturedAt = capturedAt
        self.source = source
        self.completeness = completeness
        self.totalCapacityBytes = totalCapacityBytes
        self.availableCapacityBytes = availableCapacityBytes
        self.bootBytesRead = bootBytesRead
        self.bootBytesWritten = bootBytesWritten
        self.smartOverallPassed = smartOverallPassed
        self.criticalWarningBits = criticalWarningBits
        self.temperatureCelsius = temperatureCelsius
        self.availableSparePercent = availableSparePercent
        self.availableSpareThresholdPercent = availableSpareThresholdPercent
        self.percentageUsed = percentageUsed
        self.totalBytesRead = totalBytesRead
        self.totalBytesWritten = totalBytesWritten
        self.hostReadCommands = hostReadCommands
        self.hostWriteCommands = hostWriteCommands
        self.powerOnHours = powerOnHours
        self.powerCycles = powerCycles
        self.unsafeShutdowns = unsafeShutdowns
        self.mediaAndIntegrityErrors = mediaAndIntegrityErrors
        self.errorLogEntries = errorLogEntries
        self.crcErrorCount = crcErrorCount
        self.reallocatedSectors = reallocatedSectors
        self.reportedUncorrectable = reportedUncorrectable
        self.pendingSectors = pendingSectors
        self.offlineUncorrectable = offlineUncorrectable
        self.failingAttributes = failingAttributes
        self.freeSpaceKnown = freeSpaceKnown
        self.volumeCapacityBytes = volumeCapacityBytes
        self.mountPath = mountPath
        self.overallHealthTier = overallHealthTier
        self.overallHealthRating = overallHealthRating
        self.ssdLifetimeLeftPercent = ssdLifetimeLeftPercent
        self.lifetimeLevel = lifetimeLevel
        self.thermalAndSpaceRating = thermalAndSpaceRating
        self.dualSourceVerification = dualSourceVerification
        self.dualSourceMismatchDetail = dualSourceMismatchDetail
        self.indicators = indicators
        self.findings = findings
        self.healthBreakdown = healthBreakdown
    }

    public var usedCapacityBytes: UInt64 {
        totalCapacityBytes > availableCapacityBytes ? (totalCapacityBytes - availableCapacityBytes) : 0
    }

    /// True when free space comes from a real mounted volume on this disk.
    public var hasKnownFreeSpace: Bool {
        freeSpaceKnown != false && freeSpaceDenominator > 0
    }

    private var freeSpaceDenominator: UInt64 {
        if let vol = volumeCapacityBytes, vol > 0 { return vol }
        return totalCapacityBytes
    }

    /// Free space as a share of the mounted volume (APFS container) size.
    /// Returns 0 when unknown — check `hasKnownFreeSpace` before judging it.
    public var freeSpacePercent: Double {
        guard hasKnownFreeSpace else { return 0 }
        let pct = (Double(availableCapacityBytes) / Double(freeSpaceDenominator)) * 100.0
        return min(100.0, max(0.0, pct))
    }

    public func redactedSerial(hideSerial: Bool) -> String {
        guard !serialNumber.isEmpty else { return "Unavailable" }
        guard hideSerial else { return serialNumber }
        if serialNumber.count <= 4 {
            return "••••"
        }
        let suffix = serialNumber.suffix(4)
        return "••••••••\(suffix)"
    }
}

// MARK: - System Swap, Uptime & Per-Process Write Telemetry

public struct ProcessWriteSummary: Identifiable, Equatable, Sendable {
    public var id: Int32 { pid }
    public let pid: Int32
    public let processName: String
    public let executablePath: String
    public let bytesWritten: UInt64
    public let bytesRead: UInt64

    public init(pid: Int32, processName: String, executablePath: String, bytesWritten: UInt64, bytesRead: UInt64) {
        self.pid = pid
        self.processName = processName
        self.executablePath = executablePath
        self.bytesWritten = bytesWritten
        self.bytesRead = bytesRead
    }
}

public struct InstallationAdvisory: Identifiable, Equatable, Sendable {
    public let id: String
    public let isWarning: Bool
    public let title: String
    public let explanation: String
    public let commandOrStepHint: String?

    public init(id: String, isWarning: Bool, title: String, explanation: String, commandOrStepHint: String? = nil) {
        self.id = id
        self.isWarning = isWarning
        self.title = title
        self.explanation = explanation
        self.commandOrStepHint = commandOrStepHint
    }
}

public struct SystemRuntimeSummary: Equatable, Sendable {
    public let bootDate: Date
    public let uptimeSeconds: TimeInterval
    public let physicalRAMBytes: UInt64
    public let swapTotalBytes: UInt64
    public let swapUsedBytes: UInt64
    public let swapFreeBytes: UInt64
    public let swapEncrypted: Bool
    public let sumProcessBytesWritten: UInt64
    public let sumProcessBytesRead: UInt64
    public let smartctlPath: String?
    public let drivedbPath: String?
    public let isEmbeddedSmartctl: Bool
    public let chipBrand: String
    public let cpuCoreCount: Int
    public let macOSVersion: String
    public let isArm64Native: Bool
    public let isRosettaTranslated: Bool
    public let bundlePath: String
    public let isAppTranslocated: Bool
    public let isInstalledInApplications: Bool
    /// When Setup Assistant finished on this Mac (`/var/db/.AppleSetupDone`). Lower bound for the internal SSD's age.
    public let macSetupDate: Date?

    public init(
        bootDate: Date,
        uptimeSeconds: TimeInterval,
        physicalRAMBytes: UInt64,
        swapTotalBytes: UInt64,
        swapUsedBytes: UInt64,
        swapFreeBytes: UInt64,
        swapEncrypted: Bool,
        sumProcessBytesWritten: UInt64,
        sumProcessBytesRead: UInt64,
        smartctlPath: String?,
        drivedbPath: String? = nil,
        isEmbeddedSmartctl: Bool = false,
        chipBrand: String = "Apple Silicon",
        cpuCoreCount: Int = 8,
        macOSVersion: String = "",
        isArm64Native: Bool = true,
        isRosettaTranslated: Bool = false,
        bundlePath: String = "",
        isAppTranslocated: Bool = false,
        isInstalledInApplications: Bool = true,
        macSetupDate: Date? = nil
    ) {
        self.bootDate = bootDate
        self.uptimeSeconds = max(1, uptimeSeconds)
        self.physicalRAMBytes = physicalRAMBytes
        self.swapTotalBytes = swapTotalBytes
        self.swapUsedBytes = swapUsedBytes
        self.swapFreeBytes = swapFreeBytes
        self.swapEncrypted = swapEncrypted
        self.sumProcessBytesWritten = sumProcessBytesWritten
        self.sumProcessBytesRead = sumProcessBytesRead
        self.smartctlPath = smartctlPath
        self.drivedbPath = drivedbPath
        self.isEmbeddedSmartctl = isEmbeddedSmartctl
        self.chipBrand = chipBrand
        self.cpuCoreCount = cpuCoreCount
        self.macOSVersion = macOSVersion
        self.isArm64Native = isArm64Native
        self.isRosettaTranslated = isRosettaTranslated
        self.bundlePath = bundlePath
        self.isAppTranslocated = isAppTranslocated
        self.isInstalledInApplications = isInstalledInApplications
        self.macSetupDate = macSetupDate
    }

    public var isAppleMSeriesDetected: Bool {
        let lower = chipBrand.lowercased()
        return isArm64Native || lower.contains("apple m") || lower.contains("apple silicon")
    }

    /// Generates helpful, reassuring diagnostics when a user force-installs / force-opens PulseDisk
    /// (Gatekeeper AppTranslocation, running outside `/Applications`, Rosetta 2 translation, or non-M-series hardware).
    public var installationAdvisories: [InstallationAdvisory] {
        var list: [InstallationAdvisory] = []

        if isRosettaTranslated || !isArm64Native {
            list.append(
                InstallationAdvisory(
                    id: "non-native-arch-notice",
                    isWarning: true,
                    title: isRosettaTranslated
                        ? "Running Under Rosetta 2 Translation (Force-Launched Non-Native Mode)"
                        : "Non-Apple-Silicon Hardware Detected (\(chipBrand))",
                    explanation: "PulseDisk and its embedded `smartctl 7.5` engine are purpose-built for native Apple Silicon M-series Macs (`M1`–`M5`, `arm64`). When force-installed or translated on non-M-series environments, Apple Fabric NVMe sensors may be unavailable — PulseDisk automatically locks into safe 100% read-only fallback mode and will NEVER touch or risk your drive.",
                    commandOrStepHint: "In Finder, Get Info on PulseDisk.app and ensure 'Open using Rosetta' is unchecked on M-series Macs."
                )
            )
        }

        if isAppTranslocated {
            list.append(
                InstallationAdvisory(
                    id: "gatekeeper-apptranslocation",
                    isWarning: true,
                    title: "macOS Gatekeeper AppTranslocation Active (Force-Opened From Quarantine)",
                    explanation: "Because PulseDisk is a 100% free community open-source app (signed ad-hoc without a paid Apple Developer ID subscription), macOS launched it inside a temporary randomized path (`/AppTranslocation/`). Drag `PulseDisk.app` into `/Applications` so updates and local settings stay tidy.",
                    commandOrStepHint: "xattr -dr com.apple.quarantine /Applications/PulseDisk.app"
                )
            )
        } else if !isInstalledInApplications && bundlePath.hasSuffix(".app") {
            list.append(
                InstallationAdvisory(
                    id: "outside-applications-folder",
                    isWarning: false,
                    title: "Running From Custom Folder (\(URL(fileURLWithPath: bundlePath).deletingLastPathComponent().lastPathComponent))",
                    explanation: "PulseDisk works cleanly from any folder in 100% read-only mode. For permanent installation and Spotlight launching, move `PulseDisk.app` into `/Applications`.",
                    commandOrStepHint: "cp -R \"\(bundlePath)\" /Applications/"
                )
            )
        }

        return list
    }

    public var uptimeDays: Double {
        max(uptimeSeconds / 86_400.0, 1.0 / 24.0)
    }

    public var formattedUptime: String {
        let totalMinutes = Int(uptimeSeconds / 60)
        let days = totalMinutes / (60 * 24)
        let hours = (totalMinutes % (60 * 24)) / 60
        let mins = totalMinutes % 60
        if days > 0 {
            return "\(days)d \(hours)h \(mins)m"
        } else if hours > 0 {
            return "\(hours)h \(mins)m"
        }
        return "\(max(1, mins))m"
    }
}

// MARK: - Byte & TBW Formatting Helpers (Base-10 Decimal Storage Standard: 1 TB = 10^12 B)

public enum StorageFormatter {
    public static let nvmeDataUnitBytes: UInt64 = 512_000 // 1,000 * 512B per NVMe spec

    public static func bytes(_ value: UInt64, decimals: Int = 2) -> String {
        let d = Double(value)
        if d >= 1_000_000_000_000_000 {
            return String(format: "%.\(decimals)f PB", d / 1_000_000_000_000_000.0)
        } else if d >= 1_000_000_000_000 {
            return String(format: "%.\(decimals)f TB", d / 1_000_000_000_000.0)
        } else if d >= 1_000_000_000 {
            return String(format: "%.\(decimals)f GB", d / 1_000_000_000.0)
        } else if d >= 1_000_000 {
            return String(format: "%.1f MB", d / 1_000_000.0)
        } else if d >= 1_000 {
            return String(format: "%.0f KB", d / 1_000.0)
        }
        return "\(value) B"
    }

    public static func gbPerDay(fromBytesPerDay bytesPerDay: Double) -> String {
        let gb = bytesPerDay / 1_000_000_000.0
        if gb >= 100 {
            return String(format: "%.0f GB/day", gb)
        } else if gb >= 10 {
            return String(format: "%.1f GB/day", gb)
        } else if gb >= 0.1 {
            return String(format: "%.2f GB/day", gb)
        }
        return String(format: "%.0f MB/day", bytesPerDay / 1_000_000.0)
    }

    public static func years(_ years: Double) -> String {
        if years >= 50 {
            return "50+ yrs"
        } else if years >= 10 {
            return String(format: "%.1f yrs", years)
        } else if years >= 1 {
            return String(format: "%.1f yrs", years)
        } else {
            let months = max(1, Int((years * 12.0).rounded()))
            return "\(months) mos"
        }
    }
}
