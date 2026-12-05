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
}

public enum SmartctlOutputParser {
    /// Decodes either `smartctl --json=c` output OR pasted plain-text `smartctl -a` output!
    public static func parse(_ rawOutput: String, fallbackBSDName: String = "disk0") -> ParsedSmartctlReport? {
        let trimmed = rawOutput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if trimmed.first == "{", let data = trimmed.data(using: .utf8),
           let jsonObj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return parseJSONDictionary(jsonObj, fallbackBSDName: fallbackBSDName)
        }
        return parsePlainText(trimmed, fallbackBSDName: fallbackBSDName)
    }

    public static func parseJSONDictionary(_ root: [String: Any], fallbackBSDName: String = "disk0") -> ParsedSmartctlReport? {
        var bsd = fallbackBSDName
        var proto: DriveProtocolKind = .nvme
        if let dev = root["device"] as? [String: Any] {
            if let name = dev["name"] as? String {
                bsd = name.replacingOccurrences(of: "/dev/", with: "")
            }
            if let typeStr = (dev["type"] as? String ?? dev["protocol"] as? String)?.lowercased() {
                if typeStr.contains("nvme") {
                    proto = .nvme
                } else if typeStr.contains("sat") || typeStr.contains("ata") {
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
                    || text.contains("empty identify data") {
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

        if let tempDict = root["temperature"] as? [String: Any], let c = intVal(tempDict["current"]) {
            report.temperatureCelsius = c
        }
        if let pohDict = root["power_on_time"] as? [String: Any], let h = u64(pohDict["hours"]) {
            report.powerOnHours = h
        }
        if let pcc = u64(root["power_cycle_count"]) {
            report.powerCycles = pcc
        }

        // NVMe Health Log (`nvme_smart_health_information_log`)
        if let nvme = root["nvme_smart_health_information_log"] as? [String: Any] {
            report.protocolKind = .nvme
            if let cw = intVal(nvme["critical_warning"]) {
                report.criticalWarning = UInt8(clamping: cw)
            }
            if let t = intVal(nvme["temperature"]) {
                report.temperatureCelsius = t
            }
            report.availableSpare = intVal(nvme["available_spare"])
            report.availableSpareThreshold = intVal(nvme["available_spare_threshold"])
            report.percentageUsed = intVal(nvme["percentage_used"])

            if let duRead = u64(nvme["data_units_read"]) {
                report.totalBytesRead = duRead * StorageFormatter.nvmeDataUnitBytes
            }
            if let duWrite = u64(nvme["data_units_written"]) {
                report.totalBytesWritten = duWrite * StorageFormatter.nvmeDataUnitBytes
            }
            report.hostReadCommands = u64(nvme["host_reads"])
            report.hostWriteCommands = u64(nvme["host_writes"])
            report.powerCycles = u64(nvme["power_cycles"]) ?? report.powerCycles
            report.powerOnHours = u64(nvme["power_on_hours"]) ?? report.powerOnHours
            report.unsafeShutdowns = u64(nvme["unsafe_shutdowns"])
            report.mediaErrors = u64(nvme["media_errors"])
            report.errorLogEntries = u64(nvme["num_err_log_entries"])
        }

        // ATA / SATA SMART Attributes Table (`ata_smart_attributes.table`)
        if let ata = root["ata_smart_attributes"] as? [String: Any],
           let table = ata["table"] as? [[String: Any]] {
            if report.protocolKind != .nvme {
                report.protocolKind = .ata
            }
            for row in table {
                let attrId = intVal(row["id"]) ?? -1
                let name = (row["name"] as? String ?? "").lowercased()
                let normVal = intVal(row["value"])
                let rawDict = row["raw"] as? [String: Any]
                let rawVal = u64(rawDict?["value"])

                switch attrId {
                case 5:
                    report.reallocatedSectors = rawVal
                case 9:
                    if report.powerOnHours == nil { report.powerOnHours = rawVal }
                case 12:
                    if report.powerCycles == nil { report.powerCycles = rawVal }
                case 173, 177, 231, 233:
                    // SSD Wear Leveling / Life Left normalized attribute (100 -> 0)
                    if let nv = normVal, nv >= 0, nv <= 100, report.percentageUsed == nil {
                        report.percentageUsed = max(0, 100 - nv)
                    }
                case 194, 190:
                    if report.temperatureCelsius == nil, let rv = rawVal, rv < 130 {
                        report.temperatureCelsius = Int(rv)
                    }
                case 199:
                    report.crcErrorCount = rawVal
                case 241:
                    if report.totalBytesWritten == nil, let rv = rawVal {
                        if name.contains("gib") || name.contains("gb") {
                            report.totalBytesWritten = rv * 1_000_000_000
                        } else {
                            // Standard 512-byte LBAs
                            report.totalBytesWritten = rv * 512
                        }
                    }
                case 242:
                    if report.totalBytesRead == nil, let rv = rawVal {
                        if name.contains("gib") || name.contains("gb") {
                            report.totalBytesRead = rv * 1_000_000_000
                        } else {
                            report.totalBytesRead = rv * 512
                        }
                    }
                default:
                    break
                }
            }
        }

        let hasAnyData = !report.model.isEmpty
            || report.percentageUsed != nil
            || report.totalBytesWritten != nil
            || report.smartPassed != nil
            || report.usbBridgeBlocked
        return hasAnyData ? report : nil
    }

    public static func parsePlainText(_ text: String, fallbackBSDName: String = "disk0") -> ParsedSmartctlReport? {
        var report = ParsedSmartctlReport(
            bsdName: fallbackBSDName,
            model: "",
            serial: "",
            firmware: "",
            protocolKind: .nvme,
            capacityBytes: 0,
            smartPassed: nil,
            usbBridgeBlocked: false
        )

        var matchedFields = 0
        let lines = text.components(separatedBy: .newlines)
        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }

            let lower = line.lowercased()
            if lower.contains("operation not supported by device") || lower.contains("unknown usb bridge") {
                report.usbBridgeBlocked = true
                matchedFields += 1
            }

            if lower.hasPrefix("smart overall-health self-assessment test result:") {
                report.smartPassed = lower.contains("passed") || lower.contains("ok")
                matchedFields += 1
                continue
            }

            guard let colonIdx = line.firstIndex(of: ":") else { continue }
            let key = line[..<colonIdx].trimmingCharacters(in: .whitespaces).lowercased()
            let val = line[line.index(after: colonIdx)...].trimmingCharacters(in: .whitespaces)

            switch key {
            case "model number", "device model", "product":
                report.model = val
                matchedFields += 1
            case "serial number":
                report.serial = val
                matchedFields += 1
            case "firmware version":
                report.firmware = val
                matchedFields += 1
            case "total nvm capacity", "user capacity":
                if let bytes = firstUnsignedInteger(in: val) {
                    report.capacityBytes = bytes
                }
            case "critical warning":
                if val.lowercased().hasPrefix("0x"),
                   let hex = UInt8(val.dropFirst(2).prefix(2), radix: 16) {
                    report.criticalWarning = hex
                    matchedFields += 1
                }
            case "temperature":
                if let temp = firstUnsignedInteger(in: val) {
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
                    report.totalBytesRead = units * StorageFormatter.nvmeDataUnitBytes
                    matchedFields += 1
                }
            case "data units written":
                if let units = firstUnsignedInteger(in: val) {
                    report.totalBytesWritten = units * StorageFormatter.nvmeDataUnitBytes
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

        return matchedFields > 0 ? report : nil
    }

    private static func firstUnsignedInteger(in text: String) -> UInt64? {
        var digits = ""
        var started = false
        for ch in text {
            if ch.isNumber {
                digits.append(ch)
                started = true
            } else if started && (ch == "," || ch == "_" || ch == ".") {
                if ch == "." { break }
                continue
            } else if started {
                break
            }
        }
        return digits.isEmpty ? nil : UInt64(digits)
    }

    private static func u64(_ any: Any?) -> UInt64? {
        if let n = any as? UInt64 { return n }
        if let n = any as? Int { return n >= 0 ? UInt64(n) : nil }
        if let n = any as? Int64 { return n >= 0 ? UInt64(n) : nil }
        if let n = any as? NSNumber { return n.int64Value >= 0 ? n.uint64Value : nil }
        return nil
    }

    private static func intVal(_ any: Any?) -> Int? {
        if let n = any as? Int { return n }
        if let n = any as? NSNumber { return n.intValue }
        return nil
    }
}

public enum SmartctlReadOnlyRunner {
    /// Walks the read-only bridge probe ladder (`auto` -> `nvme` -> `sat` -> `sat,16` -> `sntjmicron` -> `sntasmedia` -> `sntrealtek`)
    /// using the embedded `smartctl` + `drivedb.h` so cooperative USB-NVMe/SATA enclosures unlock with zero external dependencies.
    public static func queryDiskReadOnly(
        executablePath: String,
        drivedbPath: String? = nil,
        bsdName: String,
        isInternal: Bool
    ) -> ParsedSmartctlReport? {
        let ladder: [SmartctlBridgeMode] = isInternal
            ? [.auto, .nvme]
            : [.auto, .nvme, .sat, .sat16, .sntjmicron, .sntasmedia, .sntrealtek]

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

            guard let raw = runProcessSynchronously(executablePath: cmd.executablePath, arguments: cmd.arguments),
                  let parsed = SmartctlOutputParser.parse(raw, fallbackBSDName: bsdName) else {
                continue
            }

            if parsed.percentageUsed != nil || parsed.totalBytesWritten != nil || parsed.smartPassed != nil {
                return parsed
            }
            if parsed.usbBridgeBlocked && blockedFallback == nil {
                blockedFallback = parsed
            }
        }
        return blockedFallback
    }

    private static func runProcessSynchronously(executablePath: String, arguments: [String]) -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executablePath)
        proc.arguments = arguments

        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = Pipe()

        do {
            try proc.run()
        } catch {
            return nil
        }

        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        return String(data: data, encoding: .utf8)
    }
}
