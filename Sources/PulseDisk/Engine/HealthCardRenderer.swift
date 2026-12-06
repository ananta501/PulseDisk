import AppKit
import CoreGraphics
import PulseDiskCore
import SwiftUI

/// Renders a crisp Retina `2x` Wnapper-styled Shareable SSD Health & Lifespan Card (`PNG`)
/// with hardware serial numbers redacted by default — safe for AppleCare, forums, or resale proof!
@MainActor
enum HealthCardRenderer {
    static func renderCardPNGData(
        snapshot: DriveSnapshot,
        projection: LifespanProjection,
        runtime: SystemRuntimeSummary?,
        hideSerial: Bool,
        isDark: Bool
    ) -> Data? {
        let cardView = ShareableHealthCardView(
            snapshot: snapshot,
            projection: projection,
            runtime: runtime,
            hideSerial: hideSerial,
            isDark: isDark
        )
        .frame(width: 760, height: 440)

        if #available(macOS 13.0, *) {
            let renderer = ImageRenderer(content: cardView)
            renderer.scale = 2.0
            if let nsImage = renderer.nsImage,
               let tiff = nsImage.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff) {
                return rep.representation(using: .png, properties: [:])
            }
        }
        return nil
    }
}

private struct ShareableHealthCardView: View {
    let snapshot: DriveSnapshot
    let projection: LifespanProjection
    let runtime: SystemRuntimeSummary?
    let hideSerial: Bool
    let isDark: Bool

    var body: some View {
        let theme = StudioTheme(isDark: isDark)
        let accent = theme.tierColor(snapshot.overallHealthTier)

        ZStack {
            LinearGradient(
                colors: isDark
                    ? [
                        Color(red: 0.055, green: 0.065, blue: 0.075),
                        Color(red: 0.070, green: 0.095, blue: 0.092),
                        Color(red: 0.055, green: 0.065, blue: 0.075)
                    ]
                    : [
                        Color(red: 0.92, green: 0.96, blue: 0.95),
                        Color(red: 0.95, green: 0.96, blue: 0.98),
                        Color(red: 0.91, green: 0.97, blue: 0.94)
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(alignment: .leading, spacing: 18) {
                // Header
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            PulseDiskLogoMark(size: 20)
                            Text("PulseDisk v\(PulseDiskVersion.current) · Read-Only macOS SSD Diagnostics")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(theme.secondaryText)
                        }

                        Text(snapshot.model)
                            .font(.system(size: 21, weight: .bold))
                            .foregroundColor(theme.primaryText)
                            .lineLimit(1)

                        Text("\(snapshot.volumeName) (\(snapshot.bsdName)) · \(snapshot.interconnect)")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(theme.secondaryText)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 5) {
                        Text(snapshot.overallHealthTier.displayTitle)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(accent.opacity(0.16)))

                        Text(snapshot.source.badgeTitle)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.secondaryText)
                    }
                }

                // 4 Key Metrics Grid
                let hasSmart = snapshot.overallHealthTier != .unknown
                let hasWearOrTBW = snapshot.percentageUsed != nil || snapshot.totalBytesWritten != nil
                HStack(spacing: 12) {
                    metricTile(
                        label: "OVERALL HEALTH",
                        value: hasSmart ? "\(snapshot.overallHealthRating)%" : "N/A",
                        sub: snapshot.overallHealthTier.shortBadge,
                        color: accent,
                        theme: theme
                    )
                    metricTile(
                        label: "LIFETIME LEFT",
                        value: snapshot.ssdLifetimeLeftPercent.map { "\($0)%" } ?? "N/A",
                        sub: snapshot.lifetimeLevel.displayTitle,
                        color: theme.emeraldOk,
                        theme: theme
                    )
                    metricTile(
                        label: "TOTAL WRITTEN",
                        value: snapshot.totalBytesWritten.map { StorageFormatter.bytes($0) }
                            ?? (snapshot.bootBytesWritten > 0 ? StorageFormatter.bytes(snapshot.bootBytesWritten) : "N/A"),
                        sub: snapshot.totalBytesWritten != nil
                            ? "Lifetime TBW"
                            : (snapshot.bootBytesWritten > 0 ? "Since Boot" : "Not reported"),
                        color: theme.systemBlueAccent,
                        theme: theme
                    )
                    metricTile(
                        label: "DAILY WRITE PACE",
                        value: hasWearOrTBW ? StorageFormatter.gbPerDay(fromBytesPerDay: projection.effectiveBytesPerDay) : "N/A",
                        sub: hasWearOrTBW ? "\(StorageFormatter.bytes(projection.annualProjectedWriteBytes))/yr" : "No S.M.A.R.T.",
                        color: theme.amberWarn,
                        theme: theme
                    )
                }

                // Trajectory Box
                VStack(alignment: .leading, spacing: 6) {
                    Text(hasWearOrTBW ? "LIFESPAN TRAJECTORY PROJECTION" : "S.M.A.R.T. TELEMETRY STATUS")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.6)
                        .foregroundColor(theme.sectionHeaderText)

                    Text(hasWearOrTBW ? projection.plainHeadline : "S.M.A.R.T. wear telemetry is not exposed over this USB bridge")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(theme.primaryText)

                    Text(hasWearOrTBW
                         ? projection.plainExplanation
                         : "macOS's built-in USB driver blocks S.M.A.R.T. pass-through on most USB enclosures. Thunderbolt 3/4/5 enclosures expose native NVMe S.M.A.R.T. automatically.")
                        .font(.system(size: 11))
                        .foregroundColor(theme.secondaryText)
                        .lineLimit(2)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.subtleTrackFill))

                Spacer(minLength: 0)

                // Footer
                HStack {
                    Text(snapshot.hasKnownFreeSpace
                         ? "Free Space: \(StorageFormatter.bytes(snapshot.availableCapacityBytes)) / \(StorageFormatter.bytes(snapshot.volumeCapacityBytes ?? snapshot.totalCapacityBytes)) (\(String(format: "%.0f%%", snapshot.freeSpacePercent)))"
                         : "Free Space: not mounted")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(theme.secondaryText)
                    Spacer()
                    if let temp = snapshot.temperatureCelsius {
                        Text("Temp: \(temp) °C  ·  ")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(theme.secondaryText)
                    }
                    Text("100% Free & Strictly Read-Only")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(theme.signalMint)
                }
            }
            .padding(26)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(isDark ? Color(red: 0.11, green: 0.12, blue: 0.15).opacity(0.94) : Color.white.opacity(0.92))
                    .shadow(color: Color.black.opacity(isDark ? 0.42 : 0.14), radius: 22, y: 8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(theme.flatCardBorder, lineWidth: 1)
            )
            .padding(28)
        }
    }

    private func metricTile(label: String, value: String, sub: String, color: Color, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9.5, weight: .bold))
                .foregroundColor(theme.sectionHeaderText)
            Text(value)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundColor(theme.primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(color)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(theme.subtleTrackFill))
    }
}
