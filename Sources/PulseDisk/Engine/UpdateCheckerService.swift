import Foundation
import PulseDiskCore

public struct AvailableAppUpdate: Equatable, Sendable {
    public let version: String
    public let tagName: String
    public let releaseURL: URL
    public let dmgDownloadURL: URL?
    public let zipDownloadURL: URL?
    public let checksumsURL: URL?
    public let releaseNotes: String
}

/// Strictly opt-in / user-initiated GitHub Releases update checker (zero third-party frameworks).
/// Never phones home automatically unless the user explicitly enables "Check for updates on launch"
/// or clicks "Check for Updates…".
public enum UpdateCheckerService {
    public static let latestReleaseAPI = URL(string: "https://api.github.com/repos/ananta501/PulseDisk/releases/latest")!

    public enum CheckResult: Equatable, Sendable {
        case updateAvailable(AvailableAppUpdate)
        case upToDate(currentVersion: String)
        case failed(String)
    }

    /// Compares dot-separated semantic versions (`"1.0.1"` > `"1.0.0"`, `"1.10.0"` > `"1.2.0"`).
    public static func isNewerVersion(_ candidate: String, than current: String) -> Bool {
        let a = parseSemVer(candidate)
        let b = parseSemVer(current)
        let count = max(a.count, b.count)
        for i in 0..<count {
            let av = i < a.count ? a[i] : 0
            let bv = i < b.count ? b[i] : 0
            if av != bv { return av > bv }
        }
        return false
    }

    private static func parseSemVer(_ raw: String) -> [Int] {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "^v", with: "", options: .regularExpression)
            .components(separatedBy: CharacterSet(charactersIn: "-+"))
            .first ?? ""
        return cleaned.split(separator: ".").map { Int($0) ?? 0 }
    }

    public static func checkLatestRelease(currentVersion: String = PulseDiskVersion.current) async -> CheckResult {
        var req = URLRequest(url: latestReleaseAPI)
        req.timeoutInterval = 10
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("PulseDisk/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return .failed("GitHub returned HTTP \(http.statusCode).")
            }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tagName = json["tag_name"] as? String else {
                return .failed("Could not read latest release information.")
            }

            let cleanVersion = tagName.hasPrefix("v") ? String(tagName.dropFirst()) : tagName
            guard isNewerVersion(cleanVersion, than: currentVersion) else {
                return .upToDate(currentVersion: currentVersion)
            }

            let htmlStr = (json["html_url"] as? String) ?? "https://github.com/ananta501/PulseDisk/releases/latest"
            let releaseURL = URL(string: htmlStr) ?? URL(string: "https://github.com/ananta501/PulseDisk/releases/latest")!
            let body = (json["body"] as? String) ?? ""

            var dmgURL: URL? = nil
            var zipURL: URL? = nil
            var checksumsURL: URL? = nil
            if let assets = json["assets"] as? [[String: Any]] {
                for asset in assets {
                    guard let name = asset["name"] as? String,
                          let dl = asset["browser_download_url"] as? String,
                          let url = URL(string: dl) else { continue }
                    let lower = name.lowercased()
                    if dmgURL == nil && lower.hasSuffix(".dmg") {
                        dmgURL = url
                    } else if zipURL == nil && lower.hasSuffix(".zip") {
                        zipURL = url
                    } else if checksumsURL == nil && lower == "sha256sums.txt" {
                        checksumsURL = url
                    }
                }
            }

            return .updateAvailable(
                AvailableAppUpdate(
                    version: cleanVersion,
                    tagName: tagName,
                    releaseURL: releaseURL,
                    dmgDownloadURL: dmgURL,
                    zipDownloadURL: zipURL,
                    checksumsURL: checksumsURL,
                    releaseNotes: body
                )
            )
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}
