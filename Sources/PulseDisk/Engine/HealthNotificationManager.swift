import Foundation
import PulseDiskCore
import UserNotifications

/// Delivers optional native macOS notifications for thermal warnings, low free space,
/// and S.M.A.R.T. pre-fail/failure alerts with a per-alert cooldown so it never spams.
@MainActor
final class HealthNotificationManager {
    static let shared = HealthNotificationManager()

    private let cooldownSeconds: TimeInterval = 6 * 3600
    private var lastSentByKey: [String: Date] = [:]

    private init() {}

    /// `UNUserNotificationCenter.current()` requires a valid `.app` bundle on macOS.
    private var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    func requestPermissionIfNeeded() {
        guard isBundledApp else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func evaluateAndNotify(drives: [DriveSnapshot], preferences: AppPreferences) {
        guard preferences.enableHealthNotifications, isBundledApp else { return }
        let now = Date()

        for drive in drives where drive.source != .smartctlPasted && !drive.isReferenceProfile {
            // 1. Critical / Pre-Fail S.M.A.R.T. alert
            if drive.overallHealthTier == .failed || drive.overallHealthTier == .preFail {
                let topFinding = drive.findings.first(where: { $0.severity == drive.overallHealthTier })?.title
                    ?? drive.overallHealthTier.displayTitle
                postIfCooledDown(
                    key: "health|\(drive.diskIdentity)|\(drive.overallHealthTier.rawValue)",
                    title: "\(drive.volumeName): \(drive.overallHealthTier == .failed ? "Immediate Backup Recommended" : "Elevated Drive Wear")",
                    body: topFinding,
                    now: now
                )
            }

            // 2. Thermal warning
            if let temp = drive.temperatureCelsius, temp >= preferences.tempWarningCelsius {
                postIfCooledDown(
                    key: "temp|\(drive.diskIdentity)",
                    title: "\(drive.volumeName) is running warm (\(temp) °C)",
                    body: "Drive temperature exceeded your \(preferences.tempWarningCelsius) °C alert threshold.",
                    now: now
                )
            }

            // 3. Low free space warning
            if drive.hasKnownFreeSpace && drive.freeSpacePercent < preferences.freeSpaceWarningPercent {
                let freePct = Int(drive.freeSpacePercent.rounded(.down))
                postIfCooledDown(
                    key: "space|\(drive.diskIdentity)",
                    title: "\(drive.volumeName) is low on free space (\(freePct)%)",
                    body: "Only \(StorageFormatter.bytes(drive.availableCapacityBytes, decimals: 1)) free — freeing space reduces SSD write amplification.",
                    now: now
                )
            }
        }
    }

    private func postIfCooledDown(key: String, title: String, body: String, now: Date) {
        if let last = lastSentByKey[key], now.timeIntervalSince(last) < cooldownSeconds {
            return
        }
        lastSentByKey[key] = now

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let req = UNNotificationRequest(
            identifier: "pulsedisk.\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(req, withCompletionHandler: nil)
    }
}
