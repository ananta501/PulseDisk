import Foundation

public struct KnownSSDTBWSpec: Equatable, Sendable {
    public let familyName: String
    public let ratedTBWBytes: UInt64
    public let matchedCapacityLabel: String

    public init(familyName: String, ratedTBWBytes: UInt64, matchedCapacityLabel: String) {
        self.familyName = familyName
        self.ratedTBWBytes = ratedTBWBytes
        self.matchedCapacityLabel = matchedCapacityLabel
    }
}

/// Offline, read-only manufacturer TBW specification lookup for common NVMe & SATA SSDs.
/// Uses standard published endurance per TB (e.g. Samsung 990 Pro = 600 TBW/TB, Crucial P3 Plus QLC = 220 TBW/TB),
/// rounded to the nearest standard retail capacity tier (250 GB / 500 GB / 1 TB / 2 TB / 4 TB / 8 TB).
/// Apple Silicon internal SSDs do not publish official TBW ratings, so they intentionally return `nil`
/// and use capacity-scaled TLC class + live S.M.A.R.T. wear-implied estimates instead.
public enum KnownSSDTBWCatalog {
    private struct FamilyRule {
        let keywords: [String]
        let familyName: String
        let tbwPerTB: Double
        let minTBW: Double
    }

    private static let rules: [FamilyRule] = [
        // Samsung NVMe & SATA
        FamilyRule(keywords: ["990 pro"], familyName: "Samsung 990 PRO", tbwPerTB: 600, minTBW: 600),
        FamilyRule(keywords: ["990 evo"], familyName: "Samsung 990 EVO", tbwPerTB: 600, minTBW: 600),
        FamilyRule(keywords: ["980 pro"], familyName: "Samsung 980 PRO", tbwPerTB: 600, minTBW: 150),
        FamilyRule(keywords: ["970 evo plus"], familyName: "Samsung 970 EVO Plus", tbwPerTB: 600, minTBW: 150),
        FamilyRule(keywords: ["970 pro"], familyName: "Samsung 970 PRO", tbwPerTB: 1200, minTBW: 600),
        FamilyRule(keywords: ["870 evo"], familyName: "Samsung 870 EVO", tbwPerTB: 600, minTBW: 150),
        FamilyRule(keywords: ["870 qvo"], familyName: "Samsung 870 QVO", tbwPerTB: 360, minTBW: 360),
        FamilyRule(keywords: ["t7", "pSSD t7"], familyName: "Samsung Portable T7", tbwPerTB: 600, minTBW: 300),
        FamilyRule(keywords: ["t9"], familyName: "Samsung Portable T9", tbwPerTB: 600, minTBW: 600),

        // WD / SanDisk
        FamilyRule(keywords: ["sn850x"], familyName: "WD_BLACK SN850X", tbwPerTB: 600, minTBW: 600),
        FamilyRule(keywords: ["sn850"], familyName: "WD_BLACK SN850", tbwPerTB: 600, minTBW: 300),
        FamilyRule(keywords: ["sn770"], familyName: "WD_BLACK SN770", tbwPerTB: 600, minTBW: 200),
        FamilyRule(keywords: ["sn580"], familyName: "WD Blue SN580", tbwPerTB: 600, minTBW: 150),
        FamilyRule(keywords: ["sn570"], familyName: "WD Blue SN570", tbwPerTB: 600, minTBW: 150),

        // Crucial / Micron
        FamilyRule(keywords: ["t705"], familyName: "Crucial T705", tbwPerTB: 600, minTBW: 600),
        FamilyRule(keywords: ["t700"], familyName: "Crucial T700", tbwPerTB: 600, minTBW: 600),
        FamilyRule(keywords: ["t500"], familyName: "Crucial T500", tbwPerTB: 600, minTBW: 300),
        FamilyRule(keywords: ["p5 plus"], familyName: "Crucial P5 Plus", tbwPerTB: 600, minTBW: 300),
        FamilyRule(keywords: ["p3 plus"], familyName: "Crucial P3 Plus (QLC)", tbwPerTB: 220, minTBW: 110),
        FamilyRule(keywords: ["crucial", "p3"], familyName: "Crucial P3 (QLC)", tbwPerTB: 220, minTBW: 110),
        FamilyRule(keywords: ["mx500"], familyName: "Crucial MX500", tbwPerTB: 360, minTBW: 100),

        // SK hynix & Solidigm
        FamilyRule(keywords: ["p41", "shpp41"], familyName: "SK hynix Platinum P41", tbwPerTB: 750, minTBW: 500),
        FamilyRule(keywords: ["p31", "shgp31"], familyName: "SK hynix Gold P31", tbwPerTB: 750, minTBW: 500),
        FamilyRule(keywords: ["p44 pro"], familyName: "Solidigm P44 Pro", tbwPerTB: 750, minTBW: 500),

        // Kingston, Sabrent, Lexar, Corsair
        FamilyRule(keywords: ["kc3000"], familyName: "Kingston KC3000", tbwPerTB: 800, minTBW: 400),
        FamilyRule(keywords: ["fury renegade"], familyName: "Kingston FURY Renegade", tbwPerTB: 1000, minTBW: 500),
        FamilyRule(keywords: ["rocket 4 plus"], familyName: "Sabrent Rocket 4 Plus", tbwPerTB: 700, minTBW: 350),
        FamilyRule(keywords: ["nm790"], familyName: "Lexar NM790", tbwPerTB: 1000, minTBW: 500),
        FamilyRule(keywords: ["mp600 pro"], familyName: "Corsair MP600 PRO", tbwPerTB: 700, minTBW: 700)
    ]

    /// Returns a manufacturer TBW spec when the drive model matches a known retail family and has a valid capacity.
    public static func lookup(model: String, capacityBytes: UInt64) -> KnownSSDTBWSpec? {
        let lower = model.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !lower.isEmpty, capacityBytes >= 100_000_000_000 else { return nil }
        // Apple internal SSDs never have an official published TBW rating.
        if lower.contains("apple ssd") || lower.hasPrefix("apple ") {
            return nil
        }

        for rule in rules {
            if rule.keywords.allSatisfy({ lower.contains($0) }) {
                let (tierTB, label) = nearestStandardCapacityTier(bytes: capacityBytes)
                let tbw = max(rule.minTBW, (rule.tbwPerTB * tierTB).rounded())
                let tbwBytes = UInt64(tbw) * 1_000_000_000_000
                return KnownSSDTBWSpec(
                    familyName: rule.familyName,
                    ratedTBWBytes: tbwBytes,
                    matchedCapacityLabel: label
                )
            }
        }
        return nil
    }

    private static func nearestStandardCapacityTier(bytes: UInt64) -> (Double, String) {
        let gb = Double(bytes) / 1_000_000_000.0
        let tiers: [(gb: Double, tb: Double, label: String)] = [
            (250, 0.25, "250 GB"),
            (500, 0.5, "500 GB"),
            (1000, 1.0, "1 TB"),
            (2000, 2.0, "2 TB"),
            (4000, 4.0, "4 TB"),
            (8000, 8.0, "8 TB")
        ]
        var best = tiers[0]
        var bestDist = abs(gb - best.gb)
        for tier in tiers.dropFirst() {
            let dist = abs(gb - tier.gb)
            if dist < bestDist {
                best = tier
                bestDist = dist
            }
        }
        return (best.tb, best.label)
    }
}
