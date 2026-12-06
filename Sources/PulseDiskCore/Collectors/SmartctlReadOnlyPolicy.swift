import Foundation

// MARK: - Provably Read-Only smartmontools Policy & Guard

public enum SmartctlBridgeMode: String, CaseIterable, Sendable {
    case auto = "auto"
    case nvme = "nvme"
    case sat = "sat"
    case sat16 = "sat,16"
    case sntjmicron = "sntjmicron"
    case sntasmedia = "sntasmedia"
    case sntrealtek = "sntrealtek"
    case scsi = "scsi"
}

public enum SmartctlPolicyError: Error, Equatable, CustomStringConvertible {
    case untrustedExecutable(String)
    case invalidWholeDiskNode(String)
    case forbiddenWriteOrTestFlag(String)

    public var description: String {
        switch self {
        case .untrustedExecutable(let path):
            return "Rejected untrusted smartctl executable path: \(path)"
        case .invalidWholeDiskNode(let node):
            return "Rejected non-whole-disk or unsafe device target: \(node)"
        case .forbiddenWriteOrTestFlag(let flag):
            return "Blocked non-read-only smartctl argument: \(flag)"
        }
    }
}

public struct ValidatedSmartctlCommand: Equatable, Sendable {
    public let executablePath: String
    public let arguments: [String]
}

public struct ResolvedSmartctlInstallation: Equatable, Sendable {
    public let executablePath: String
    public let drivedbPath: String?
    public let isEmbeddedInApp: Bool
}

public enum SmartctlReadOnlyPolicy {
    public static let systemFallbackSearchPaths: [String] = [
        "/opt/homebrew/bin/smartctl",
        "/opt/homebrew/sbin/smartctl",
        "/usr/local/sbin/smartctl",
        "/usr/local/bin/smartctl"
    ]

    /// Allowed read-only flags ONLY. Any self-test (-t), abort (-X), feature toggle (-s / --smart),
    /// format, or arbitrary flag is unconditionally rejected.
    private static let allowedFlags: Set<String> = [
        "--json=c",
        "-a",
        "-i",
        "-H",
        "-A",
        "-d",
        "-B"
    ]

    private static let allowedBridgeValues: Set<String> = Set(
        SmartctlBridgeMode.allCases.filter { $0 != .auto }.map(\.rawValue)
    )

    /// Resolves the built-in `PulseDisk.app/Contents/Resources/bin/smartctl` (or repo `Vendor/smartmontools/bin/smartctl`)
    /// FIRST so PulseDisk is 100% self-contained on every Apple Silicon M1-M5 Mac without requiring Homebrew!
    public static func locateSmartctlInstallation(bundleResourceURL: URL? = Bundle.main.resourceURL) -> ResolvedSmartctlInstallation? {
        let fm = FileManager.default

        // 1. Inside packaged PulseDisk.app/Contents/Resources/
        if let resURL = bundleResourceURL {
            let bundledBin = resURL.appendingPathComponent("bin/smartctl").path
            let bundledDB = resURL.appendingPathComponent("share/smartmontools/drivedb.h").path
            if fm.isExecutableFile(atPath: bundledBin) {
                return ResolvedSmartctlInstallation(
                    executablePath: bundledBin,
                    drivedbPath: fm.fileExists(atPath: bundledDB) ? bundledDB : nil,
                    isEmbeddedInApp: true
                )
            }
        }

        // 2. Repo-local Vendor/smartmontools/ during SwiftPM CLI / SelfTest runs
        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath)
        let vendorBin = cwd.appendingPathComponent("Vendor/smartmontools/bin/smartctl").path
        let vendorDB = cwd.appendingPathComponent("Vendor/smartmontools/share/drivedb.h").path
        if fm.isExecutableFile(atPath: vendorBin) {
            return ResolvedSmartctlInstallation(
                executablePath: vendorBin,
                drivedbPath: fm.fileExists(atPath: vendorDB) ? vendorDB : nil,
                isEmbeddedInApp: true
            )
        }

        // 3. System fallback paths if running standalone library outside bundle
        for path in systemFallbackSearchPaths where fm.isExecutableFile(atPath: path) {
            let brewDB = "/opt/homebrew/share/smartmontools/drivedb.h"
            return ResolvedSmartctlInstallation(
                executablePath: path,
                drivedbPath: fm.fileExists(atPath: brewDB) ? brewDB : nil,
                isEmbeddedInApp: false
            )
        }
        return nil
    }

    public static func locateInstalledSmartctl(bundleResourceBin: String? = nil) -> String? {
        if let explicit = bundleResourceBin, FileManager.default.isExecutableFile(atPath: explicit) {
            return explicit
        }
        return locateSmartctlInstallation()?.executablePath
    }

    public static func normalizeWholeDiskNode(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidate: String
        if trimmed.hasPrefix("/dev/") {
            candidate = trimmed
        } else if trimmed.hasPrefix("disk") {
            candidate = "/dev/\(trimmed)"
        } else {
            return nil
        }

        // Must match whole-disk `/dev/disk<digits>` ONLY (rejects partitions `disk0s1`, `rdisk0`, metacharacters)
        let prefix = "/dev/disk"
        guard candidate.hasPrefix(prefix) else { return nil }
        let digits = candidate.dropFirst(prefix.count)
        guard !digits.isEmpty, digits.allSatisfy({ $0.isNumber }) else { return nil }
        return candidate
    }

    public static func buildReadOnlyCommand(
        executablePath: String,
        diskNode: String,
        bridge: SmartctlBridgeMode = .auto,
        drivedbPath: String? = nil
    ) throws -> ValidatedSmartctlCommand {
        let url = URL(fileURLWithPath: executablePath)
        guard url.lastPathComponent == "smartctl" else {
            throw SmartctlPolicyError.untrustedExecutable(executablePath)
        }

        guard let normalizedNode = normalizeWholeDiskNode(diskNode) else {
            throw SmartctlPolicyError.invalidWholeDiskNode(diskNode)
        }

        var args: [String] = ["--json=c"]
        if let db = drivedbPath, db.hasSuffix("drivedb.h"), FileManager.default.fileExists(atPath: db) {
            args.append(contentsOf: ["-B", db])
        }
        args.append("-a")
        if bridge != .auto {
            args.append(contentsOf: ["-d", bridge.rawValue])
        }
        args.append(normalizedNode)

        try verifyArgumentsAreStrictlyReadOnly(args)
        return ValidatedSmartctlCommand(executablePath: executablePath, arguments: args)
    }

    public static func verifyArgumentsAreStrictlyReadOnly(_ arguments: [String]) throws {
        var idx = 0
        while idx < arguments.count {
            let token = arguments[idx]
            if idx == arguments.count - 1 && token.hasPrefix("/dev/disk") {
                guard normalizeWholeDiskNode(token) == token else {
                    throw SmartctlPolicyError.invalidWholeDiskNode(token)
                }
                idx += 1
                continue
            }

            guard allowedFlags.contains(token) else {
                throw SmartctlPolicyError.forbiddenWriteOrTestFlag(token)
            }

            if token == "-d" {
                guard idx + 1 < arguments.count else {
                    throw SmartctlPolicyError.forbiddenWriteOrTestFlag("-d <missing>")
                }
                let bridge = arguments[idx + 1]
                guard allowedBridgeValues.contains(bridge) else {
                    throw SmartctlPolicyError.forbiddenWriteOrTestFlag("-d \(bridge)")
                }
                idx += 2
                continue
            }

            if token == "-B" {
                guard idx + 1 < arguments.count else {
                    throw SmartctlPolicyError.forbiddenWriteOrTestFlag("-B <missing>")
                }
                let dbPath = arguments[idx + 1]
                guard dbPath.hasSuffix("drivedb.h"), !dbPath.contains("..") else {
                    throw SmartctlPolicyError.forbiddenWriteOrTestFlag("-B \(dbPath)")
                }
                idx += 2
                continue
            }

            idx += 1
        }
    }
}

// MARK: - Read-Only Subprocess Runner & Output Parsers (JSON + Plain Text)

public struct ParsedSmartctlReport: Equatable, Sendable {
    public var bsdName: String
    public var model: String
    public var serial: String
    public var firmware: String
    public var protocolKind: DriveProtocolKind
    public var capacityBytes: UInt64
    public var smartPassed: Bool?
    public var usbBridgeBlocked: Bool

    public var criticalWarning: UInt8?
    public var temperatureCelsius: Int?
    public var availableSpare: Int?
    public var availableSpareThreshold: Int?
    public var percentageUsed: Int?

    public var totalBytesRead: UInt64?
    public var totalBytesWritten: UInt64?
    public var hostReadCommands: UInt64?
    public var hostWriteCommands: UInt64?
    public var powerOnHours: UInt64?
    public var powerCycles: UInt64?
    public var unsafeShutdowns: UInt64?
    public var mediaErrors: UInt64?
    public var errorLogEntries: UInt64?
    public var crcErrorCount: UInt64?
    public var reallocatedSectors: UInt64?

    // SATA failure predictors
    public var reportedUncorrectable: UInt64?   // #187
    public var pendingSectors: UInt64?          // #197
    public var offlineUncorrectable: UInt64?    // #198
    /// Attributes the drive itself reports at/below its failure threshold right now.
    public var failingAttributes: [String] = []

    /// Logical sector size used to convert LBA counters to bytes (512 or 4096).
    public var logicalBlockSize: UInt64 = 512
    /// smartctl exit-status bitmask (see `man smartctl`, EXIT STATUS).
    public var smartctlExitStatus: Int32?
}

/// Unit conversions for vendor S.M.A.R.T. counters. Verified against attribute names in smartmontools `drivedb.h`.
public enum SmartctlUnits {
    /// Bytes represented by one raw unit of an ATA host read/write counter, decided by the attribute NAME
    /// (vendors reuse IDs 241/242/246 with different units). Returns nil when the counter is not host traffic
    /// (e.g. NAND writes) or the unit is unknown — an unknown unit must never be guessed.
    public static func hostTrafficBytesPerUnit(attributeName: String, logicalBlockSize: UInt64) -> UInt64? {
        let n = attributeName.lowercased()
        if n.contains("nand") || n.contains("slc") || n.contains("erase") { return nil }
        if n.contains("32mib") { return 33_554_432 }        // Intel/Solidigm: Host_Writes_32MiB
        if n.contains("mib") { return 1_048_576 }
        if n.contains("gib") { return 1_073_741_824 }       // WD/SanDisk/Kingston: *_GiB (binary)
        if n.contains("_gb") || n.hasSuffix("gb") { return 1_000_000_000 } // *_GB (decimal)
        if n.contains("lba") || n.contains("sector") { return max(512, logicalBlockSize) }
        if n == "host_writes" || n == "host_reads" { return max(512, logicalBlockSize) }
        return nil
    }

    /// Overflow-safe multiply: bad or vendor-packed raw values must never crash the app.
    public static func multiply(_ a: UInt64, _ b: UInt64) -> UInt64? {
        let (r, overflow) = a.multipliedReportingOverflow(by: b)
        return overflow ? nil : r
    }

    /// Most counters live in the low 32 bits; some vendors pack extra data above them.
    public static func counter(_ raw: UInt64) -> UInt64 {
        raw > 0xFFFF_FFFF ? (raw & 0xFFFF_FFFF) : raw
    }
}

public enum SmartctlOutputParser {
    /// Decodes either `smartctl --json=c` output OR pasted plain-text `smartctl -a` / `-x` output.
    public static func parse(_ rawOutput: String, fallbackBSDName: String = "disk0") -> ParsedSmartctlReport? {
        let trimmed = rawOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if trimmed.first == "{", let data = trimmed.data(using: .utf8),
           let jsonObj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return parseJSONDictionary(jsonObj, fallbackBSDName: fallbackBSDName)
        }
        return parsePlainText(trimmed, fallbackBSDName: fallbackBSDName)
    }

    // MARK: Shared ATA attribute logic (JSON + plain text)

    /// Ranks for "percentage used" sources: higher wins.
    private enum WearRank: Int {
        case none = 0, wearCounter173 = 1, vendorLifeAttr = 2, deviceStatistics = 3
    }

    private struct ATAAccumulator {
        var wearRank: WearRank = .none
        var writeFromDevStats = false
        var readFromDevStats = false
    }

    private static func applyATAAttribute(
        id: Int,
        name rawName: String,
        normalized: Int?,
        threshold: Int?,
        whenFailedNow: Bool,
        raw: UInt64?,
        report: inout ParsedSmartctlReport,
        acc: inout ATAAccumulator
    ) {
        let name = rawName.lowercased()

        let atThreshold: Bool = {
            guard let t = threshold, t > 0, let v = normalized else { return false }
            return v <= t
        }()
        if whenFailedNow || atThreshold {
            if !report.failingAttributes.contains(rawName) {
                report.failingAttributes.append(rawName)
            }
        }

        func setWear(_ used: Int, rank: WearRank) {
            guard used >= 0, rank.rawValue > acc.wearRank.rawValue else { return }
            report.percentageUsed = used
            acc.wearRank = rank
        }

        switch id {
        case 5:
            if let rv = raw { report.reallocatedSectors = SmartctlUnits.counter(rv) }
        case 9:
            if report.powerOnHours == nil, let rv = raw { report.powerOnHours = SmartctlUnits.counter(rv) }
        case 12:
            if report.powerCycles == nil, let rv = raw { report.powerCycles = SmartctlUnits.counter(rv) }
        case 187:
            if let rv = raw { report.reportedUncorrectable = SmartctlUnits.counter(rv) }
        case 197:
            if let rv = raw { report.pendingSectors = SmartctlUnits.counter(rv) }
        case 198:
            if let rv = raw { report.offlineUncorrectable = SmartctlUnits.counter(rv) }
        case 199:
            if let rv = raw { report.crcErrorCount = SmartctlUnits.counter(rv) }
        case 194, 190:
            if report.temperatureCelsius == nil, let rv = raw {
                let t = Int(rv & 0xFF) // upper bytes often pack min/max
                if t > 0 && t < 130 { report.temperatureCelsius = t }
            }
        case 202:
            // Crucial/Micron. "..._Remain": normalized value = % life remaining. "..._Used": raw = % used.
            if name.contains("remain"), let nv = normalized, (0...100).contains(nv) {
                setWear(100 - nv, rank: .vendorLifeAttr)
            } else if name.contains("used"), let rv = raw, rv <= 1000 {
                setWear(Int(rv), rank: .vendorLifeAttr)
            }
        case 177, 231, 233:
            // Samsung Wear_Leveling_Count, SSD_Life_Left, Intel Media_Wearout_Indicator: normalized 100 -> 0
            // Only when the NAME says it is a life/wear gauge (IDs are reused for NAND write counters).
            if (name.contains("wear") || name.contains("life")), let nv = normalized, (0...100).contains(nv) {
                setWear(100 - nv, rank: .vendorLifeAttr)
            }
        case 173:
            if (name.contains("wear") || name.contains("erase")), let nv = normalized, (0...100).contains(nv) {
                setWear(100 - nv, rank: .wearCounter173)
            }
        case 241, 246:
            // 246 is "Total_LBAs_Written" on Crucial/Micron, but other counters elsewhere — the unit check filters.
            guard !acc.writeFromDevStats, report.totalBytesWritten == nil, let rv = raw,
                  (id == 241 || name.contains("written") || name.contains("writes")),
                  let unit = SmartctlUnits.hostTrafficBytesPerUnit(attributeName: name, logicalBlockSize: report.logicalBlockSize),
                  let bytes = SmartctlUnits.multiply(rv, unit) else { break }
            report.totalBytesWritten = bytes
        case 242:
            guard !acc.readFromDevStats, report.totalBytesRead == nil, let rv = raw,
                  let unit = SmartctlUnits.hostTrafficBytesPerUnit(attributeName: name, logicalBlockSize: report.logicalBlockSize),
                  let bytes = SmartctlUnits.multiply(rv, unit) else { break }
            report.totalBytesRead = bytes
        default:
            break
        }
    }

    /// ATA Device Statistics (log 0x04) — the standardised, unit-safe source when present.
    private static func applyDeviceStatistic(
        name rawName: String,
        value: UInt64,
        report: inout ParsedSmartctlReport,
        acc: inout ATAAccumulator
    ) {
        let name = rawName.lowercased()
        if name == "logical sectors written",
           let bytes = SmartctlUnits.multiply(value, max(512, report.logicalBlockSize)) {
            report.totalBytesWritten = bytes
            acc.writeFromDevStats = true
        } else if name == "logical sectors read",
                  let bytes = SmartctlUnits.multiply(value, max(512, report.logicalBlockSize)) {
            report.totalBytesRead = bytes
            acc.readFromDevStats = true
        } else if name.hasPrefix("percentage used endurance indicator"), value <= 255 {
            report.percentageUsed = Int(value)
            acc.wearRank = .deviceStatistics
        }
    }

    // MARK: JSON (`smartctl --json=c -a`)

    public static func parseJSONDictionary(_ root: [String: Any], fallbackBSDName: String = "disk0") -> ParsedSmartctlReport? {
        var bsd = fallbackBSDName
        var proto: DriveProtocolKind = .virtualOrUnknown
        if let dev = root["device"] as? [String: Any] {
            if let name = dev["name"] as? String {
                bsd = name.replacingOccurrences(of: "/dev/", with: "")
            }
            if let typeStr = (dev["protocol"] as? String ?? dev["type"] as? String)?.lowercased() {
                if typeStr.contains("nvme") {
                    proto = .nvme
                } else if typeStr.contains("ata") || typeStr.contains("sat") {
                    proto = .ata
                } else if typeStr.contains("usb") {
                    proto = .usbBridge
                }
            }
        }

        var usbBlocked = false
        if let smartctlMeta = root["smartctl"] as? [String: Any],
           let messages = smartctlMeta["messages"] as? [[String: Any]] {
            for msg in messages {
                let text = (msg["string"] as? String ?? "").lowercased()
                if text.contains("operation not supported by device")
                    || text.contains("unknown usb bridge")
                    || text.contains("empty identify data")
                    || text.contains("unable to detect device type")
                    || text.contains("not a device of type 'scsi'") {
                    usbBlocked = true
                }
            }
        }

        let model = (root["model_name"] as? String)
            ?? ((root["nvme_pci_vendor"] as? [String: Any]) != nil ? "NVMe SSD" : "")
        let serial = (root["serial_number"] as? String) ?? ""
        let firmware = (root["firmware_version"] as? String) ?? ""

        var capacityBytes: UInt64 = 0
        if let capDict = root["user_capacity"] as? [String: Any], let b = u64(capDict["bytes"]) {
            capacityBytes = b
        } else if let nvmcap = u64(root["nvme_total_capacity"]) {
            capacityBytes = nvmcap
        }

        var smartPassed: Bool? = nil
        if let statusDict = root["smart_status"] as? [String: Any], let passed = statusDict["passed"] as? Bool {
            smartPassed = passed
        }

        var report = ParsedSmartctlReport(
            bsdName: bsd,
            model: model,
            serial: serial,
            firmware: firmware,
            protocolKind: proto,
            capacityBytes: capacityBytes,
            smartPassed: smartPassed,
            usbBridgeBlocked: usbBlocked
        )

        if let lbs = u64(root["logical_block_size"]), lbs >= 512, lbs <= 65_536 {
            report.logicalBlockSize = lbs
        }
        if let tempDict = root["temperature"] as? [String: Any], let c = intVal(tempDict["current"]), c > -40, c < 150 {
            report.temperatureCelsius = c
        }
        if let pohDict = root["power_on_time"] as? [String: Any], let h = u64(pohDict["hours"]) {
            report.powerOnHours = h
        }
        if let pcc = u64(root["power_cycle_count"]) {
            report.powerCycles = pcc
        }

        // NVMe Health Log (log page 0x02)
        if let nvme = root["nvme_smart_health_information_log"] as? [String: Any] {
            report.protocolKind = .nvme
            if let cw = intVal(nvme["critical_warning"]) {
                report.criticalWarning = UInt8(clamping: cw)
            }
            if let t = intVal(nvme["temperature"]), t > -40, t < 150 {
                report.temperatureCelsius = t
            }
            report.availableSpare = intVal(nvme["available_spare"])
            report.availableSpareThreshold = intVal(nvme["available_spare_threshold"])
            report.percentageUsed = intVal(nvme["percentage_used"])

            if let du = u64(nvme["data_units_read"]) {
                report.totalBytesRead = SmartctlUnits.multiply(du, StorageFormatter.nvmeDataUnitBytes)
            }
            if let du = u64(nvme["data_units_written"]) {
                report.totalBytesWritten = SmartctlUnits.multiply(du, StorageFormatter.nvmeDataUnitBytes)
            }
            report.hostReadCommands = u64(nvme["host_reads"])
            report.hostWriteCommands = u64(nvme["host_writes"])
            report.powerCycles = u64(nvme["power_cycles"]) ?? report.powerCycles
            report.powerOnHours = u64(nvme["power_on_hours"]) ?? report.powerOnHours
            report.unsafeShutdowns = u64(nvme["unsafe_shutdowns"])
            report.mediaErrors = u64(nvme["media_errors"])
            report.errorLogEntries = u64(nvme["num_err_log_entries"])
        }

        var acc = ATAAccumulator()

        // ATA Device Statistics first: standardised units beat vendor attributes.
        if let devStats = root["ata_device_statistics"] as? [String: Any],
           let pages = devStats["pages"] as? [[String: Any]] {
            if report.protocolKind != .nvme { report.protocolKind = .ata }
            for page in pages {
                for entry in (page["table"] as? [[String: Any]] ?? []) {
                    guard let name = entry["name"] as? String, let v = u64(entry["value"]) else { continue }
                    applyDeviceStatistic(name: name, value: v, report: &report, acc: &acc)
                }
            }
        }

        // ATA / SATA SMART Attributes Table
        if let ata = root["ata_smart_attributes"] as? [String: Any],
           let table = ata["table"] as? [[String: Any]] {
            if report.protocolKind != .nvme { report.protocolKind = .ata }
            for row in table {
                let rawDict = row["raw"] as? [String: Any]
                applyATAAttribute(
                    id: intVal(row["id"]) ?? -1,
                    name: row["name"] as? String ?? "",
                    normalized: intVal(row["value"]),
                    threshold: intVal(row["thresh"]),
                    whenFailedNow: ((row["when_failed"] as? String) ?? "").lowercased() == "now",
                    raw: u64(rawDict?["value"]),
                    report: &report,
                    acc: &acc
                )
            }
        }

        let hasAnyData = !report.model.isEmpty
            || report.percentageUsed != nil
            || report.totalBytesWritten != nil
            || report.smartPassed != nil
            || report.usbBridgeBlocked
        return hasAnyData ? report : nil
    }

    // MARK: Plain text (`smartctl -a` / `-x` pasted by the user)

    public static func parsePlainText(_ text: String, fallbackBSDName: String = "disk0") -> ParsedSmartctlReport? {
        var report = ParsedSmartctlReport(
            bsdName: fallbackBSDName,
            model: "",
            serial: "",
            firmware: "",
            protocolKind: .virtualOrUnknown,
            capacityBytes: 0,
            smartPassed: nil,
            usbBridgeBlocked: false
        )
        var acc = ATAAccumulator()
        var matchedFields = 0
        var ataRows: [(id: Int, name: String, value: Int?, thresh: Int?, failedNow: Bool, raw: UInt64?)] = []

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            let lower = line.lowercased()

            if lower.contains("operation not supported by device") || lower.contains("unknown usb bridge") {
                report.usbBridgeBlocked = true
                matchedFields += 1
            }

            if lower.hasPrefix("smart overall-health self-assessment test result:")
                || lower.hasPrefix("smart health status:") {
                report.smartPassed = lower.contains("passed") || lower.hasSuffix(": ok")
                matchedFields += 1
                continue
            }

            let tokens = line.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)

            // ATA attribute row: "ID# ATTRIBUTE_NAME FLAG VALUE WORST THRESH TYPE UPDATED WHEN_FAILED RAW_VALUE"
            if tokens.count >= 10, let id = Int(tokens[0]), (1...255).contains(id), tokens[2].lowercased().hasPrefix("0x") {
                let rawText = tokens[9...].joined(separator: " ")
                ataRows.append((
                    id: id,
                    name: tokens[1],
                    value: Int(tokens[3]),
                    thresh: Int(tokens[5]),
                    failedNow: tokens[8].uppercased() == "FAILING_NOW",
                    raw: firstUnsignedInteger(in: rawText)
                ))
                matchedFields += 1
                continue
            }

            // ATA Device Statistics row (smartctl -x): "1  0x018  6  4374373928  ---  Logical Sectors Written"
            if tokens.count >= 6, Int(tokens[0]) != nil, tokens[1].lowercased().hasPrefix("0x"), let v = UInt64(tokens[3]) {
                let name = tokens[5...].joined(separator: " ")
                applyDeviceStatistic(name: name, value: v, report: &report, acc: &acc)
                continue
            }

            guard let colonIdx = line.firstIndex(of: ":") else { continue }
            let key = line[..<colonIdx].trimmingCharacters(in: .whitespaces).lowercased()
            let val = line[line.index(after: colonIdx)...].trimmingCharacters(in: .whitespaces)

            switch key {
            case "model number":
                report.model = val
                report.protocolKind = .nvme
                matchedFields += 1
            case "device model", "product":
                report.model = val
                if report.protocolKind == .virtualOrUnknown { report.protocolKind = .ata }
                matchedFields += 1
            case "serial number":
                report.serial = val
                matchedFields += 1
            case "firmware version":
                report.firmware = val
                matchedFields += 1
            case "total nvm capacity", "user capacity", "namespace 1 size/capacity":
                if report.capacityBytes == 0, let bytes = firstUnsignedInteger(in: val) {
                    report.capacityBytes = bytes
                }
            case "sector size", "sector sizes":
                if let lbs = firstUnsignedInteger(in: val), lbs >= 512, lbs <= 65_536 {
                    report.logicalBlockSize = lbs
                }
            case "critical warning":
                if val.lowercased().hasPrefix("0x"),
                   let hex = UInt8(val.dropFirst(2).prefix(2), radix: 16) {
                    report.criticalWarning = hex
                    report.protocolKind = .nvme
                    matchedFields += 1
                }
            case "temperature":
                if let temp = firstUnsignedInteger(in: val), temp < 150 {
                    report.temperatureCelsius = Int(temp)
                    matchedFields += 1
                }
            case "available spare":
                if let sp = firstUnsignedInteger(in: val) {
                    report.availableSpare = Int(sp)
                    matchedFields += 1
                }
            case "available spare threshold":
                if let spt = firstUnsignedInteger(in: val) {
                    report.availableSpareThreshold = Int(spt)
                    matchedFields += 1
                }
            case "percentage used":
                if let pu = firstUnsignedInteger(in: val) {
                    report.percentageUsed = Int(pu)
                    matchedFields += 1
                }
            case "data units read":
                if let units = firstUnsignedInteger(in: val) {
                    report.totalBytesRead = SmartctlUnits.multiply(units, StorageFormatter.nvmeDataUnitBytes)
                    matchedFields += 1
                }
            case "data units written":
                if let units = firstUnsignedInteger(in: val) {
                    report.totalBytesWritten = SmartctlUnits.multiply(units, StorageFormatter.nvmeDataUnitBytes)
                    matchedFields += 1
                }
            case "host read commands":
                report.hostReadCommands = firstUnsignedInteger(in: val)
            case "host write commands":
                report.hostWriteCommands = firstUnsignedInteger(in: val)
            case "power cycles":
                report.powerCycles = firstUnsignedInteger(in: val)
            case "power on hours":
                report.powerOnHours = firstUnsignedInteger(in: val)
            case "unsafe shutdowns":
                report.unsafeShutdowns = firstUnsignedInteger(in: val)
            case "media and data integrity errors":
                report.mediaErrors = firstUnsignedInteger(in: val)
            case "error information log entries":
                report.errorLogEntries = firstUnsignedInteger(in: val)
            default:
                break
            }
        }

        // Apply ATA rows after the header so the logical sector size is known first.
        if !ataRows.isEmpty, report.protocolKind != .nvme {
            report.protocolKind = .ata
        }
        for row in ataRows {
            applyATAAttribute(
                id: row.id,
                name: row.name,
                normalized: row.value,
                threshold: row.thresh,
                whenFailedNow: row.failedNow,
                raw: row.raw,
                report: &report,
                acc: &acc
            )
        }

        if report.protocolKind == .virtualOrUnknown { report.protocolKind = .nvme }
        return matchedFields > 0 ? report : nil
    }

    /// First integer in a string, accepting "1,234" / "1_234" grouping and stopping at a decimal point.
    /// Returns nil on overflow instead of crashing.
    static func firstUnsignedInteger(in text: String) -> UInt64? {
        var digits = ""
        var started = false
        for ch in text {
            if ch.isASCII && ch.isNumber {
                digits.append(ch)
                started = true
            } else if started && (ch == "," || ch == "_") {
                continue
            } else if started {
                break
            }
        }
        return digits.isEmpty ? nil : UInt64(digits)
    }

    private static func u64(_ any: Any?) -> UInt64? {
        if let n = any as? NSNumber {
            // JSONSerialization numbers: reject negatives and fractions.
            let d = n.doubleValue
            guard d >= 0, d == d.rounded(.towardZero) else { return nil }
            return n.uint64Value
        }
        if let n = any as? UInt64 { return n }
        if let n = any as? Int { return n >= 0 ? UInt64(n) : nil }
        return nil
    }

    private static func intVal(_ any: Any?) -> Int? {
        if let n = any as? NSNumber { return n.intValue }
        if let n = any as? Int { return n }
        return nil
    }
}

// MARK: - Runner: bridge ladder, per-device cache, hard timeouts

public enum SmartctlReadOnlyRunner {
    /// Per-device memory of which bridge mode works (and which devices answer nothing),
    /// so refreshes don't relaunch the whole 7-step ladder against a USB enclosure every time.
    private final class BridgeModeCache: @unchecked Sendable {
        private let lock = NSLock()
        private var working: [String: SmartctlBridgeMode] = [:]
        private var unsupportedUntil: [String: Date] = [:]

        func workingMode(_ key: String) -> SmartctlBridgeMode? {
            lock.lock(); defer { lock.unlock() }
            return working[key]
        }
        func isTemporarilyUnsupported(_ key: String, now: Date) -> Bool {
            lock.lock(); defer { lock.unlock() }
            guard let until = unsupportedUntil[key] else { return false }
            return now < until
        }
        func remember(_ key: String, mode: SmartctlBridgeMode) {
            lock.lock(); defer { lock.unlock() }
            working[key] = mode
            unsupportedUntil[key] = nil
        }
        func markUnsupported(_ key: String, now: Date) {
            lock.lock(); defer { lock.unlock() }
            working[key] = nil
            unsupportedUntil[key] = now.addingTimeInterval(15 * 60)
        }
    }

    private static let cache = BridgeModeCache()

    /// Walks the read-only bridge probe ladder (`auto` -> `nvme` -> `sat` -> `sat,16` -> `sntjmicron` -> `sntasmedia` -> `sntrealtek`).
    /// Every smartctl launch has a hard timeout, so a hung USB bridge can never stall PulseDisk.
    public static func queryDiskReadOnly(
        executablePath: String,
        drivedbPath: String? = nil,
        bsdName: String,
        isInternal: Bool,
        cacheKey: String? = nil,
        timeoutSeconds: TimeInterval = 8
    ) -> ParsedSmartctlReport? {
        let key = cacheKey ?? bsdName
        let now = Date()
        if !isInternal && cache.isTemporarilyUnsupported(key, now: now) {
            return nil
        }

        let baseLadder: [SmartctlBridgeMode] = isInternal
            ? [.auto, .nvme]
            : [.auto, .nvme, .sat, .sat16, .sntjmicron, .sntasmedia, .sntrealtek]
        var ladder = baseLadder
        if let known = cache.workingMode(key) {
            ladder = [known] + baseLadder.filter { $0 != known }
        }

        var blockedFallback: ParsedSmartctlReport? = nil
        for mode in ladder {
            guard let cmd = try? SmartctlReadOnlyPolicy.buildReadOnlyCommand(
                executablePath: executablePath,
                diskNode: bsdName,
                bridge: mode,
                drivedbPath: drivedbPath
            ) else {
                continue
            }

            guard let run = runProcess(executablePath: cmd.executablePath, arguments: cmd.arguments, timeout: timeoutSeconds) else {
                continue // launch failure or timeout: try the next mode
            }
            // Bits 0-1: bad command line / device could not be opened — never trust metrics from this output,
            // but preserve USB bridge block diagnostics so external enclosures aren't mislabelled as sandboxed.
            if run.status & 0b11 != 0 {
                if blockedFallback == nil,
                   let errParsed = SmartctlOutputParser.parse(run.output, fallbackBSDName: bsdName),
                   errParsed.usbBridgeBlocked {
                    blockedFallback = errParsed
                }
                continue
            }

            guard var parsed = SmartctlOutputParser.parse(run.output, fallbackBSDName: bsdName) else {
                continue
            }
            parsed.smartctlExitStatus = run.status
            // Bit 3: SMART status says DISK FAILING. Bit 4: a pre-fail attribute is at/below threshold NOW.
            if run.status & 0b1000 != 0 { parsed.smartPassed = false }
            if run.status & 0b1_0000 != 0, parsed.failingAttributes.isEmpty {
                parsed.failingAttributes = ["Pre-fail attribute at threshold"]
            }

            if parsed.percentageUsed != nil || parsed.totalBytesWritten != nil
                || parsed.smartPassed != nil || parsed.criticalWarning != nil {
                cache.remember(key, mode: mode)
                return parsed
            }
            if parsed.usbBridgeBlocked && blockedFallback == nil {
                blockedFallback = parsed
            }
        }
        cache.markUnsupported(key, now: now)
        return blockedFallback
    }

    private final class OutputBox: @unchecked Sendable {
        var data = Data()
    }

    /// Runs a process with a hard timeout. stdout is drained on a background thread (no pipe deadlock);
    /// stderr and stdin go to /dev/null.
    private static func runProcess(executablePath: String, arguments: [String], timeout: TimeInterval) -> (output: String, status: Int32)? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executablePath)
        proc.arguments = arguments

        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = FileHandle.nullDevice
        proc.standardInput = FileHandle.nullDevice

        do {
            try proc.run()
        } catch {
            return nil
        }

        let box = OutputBox()
        let finished = DispatchSemaphore(value: 0)
        let reader = outPipe.fileHandleForReading
        DispatchQueue.global(qos: .utility).async {
            box.data = reader.readDataToEndOfFile()
            finished.signal()
        }

        if finished.wait(timeout: .now() + timeout) == .timedOut {
            proc.terminate()
            if finished.wait(timeout: .now() + 1.0) == .timedOut {
                kill(proc.processIdentifier, SIGKILL)
                _ = finished.wait(timeout: .now() + 1.0)
            }
            return nil
        }
        proc.waitUntilExit()
        return (String(decoding: box.data, as: UTF8.self), proc.terminationStatus)
    }
}
