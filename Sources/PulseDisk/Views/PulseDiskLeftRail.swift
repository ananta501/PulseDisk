import AppKit
import PulseDiskCore
import SwiftUI

/// Left Sidebar of the 2-Pane Precision Instrument Deck:
/// Clean, scannable hardware utility navigation: Physical Drives, 4 Core Workspaces,
/// Utility Actions, and Apple Silicon Built-In Engine + Settings footer.
struct PulseDiskLeftRail: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        ZStack {
            VisualEffectSurface(material: .sidebar, blendingMode: .behindWindow)
            theme.leftRailTint

            VStack(alignment: .leading, spacing: 0) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 16) {
                        brandHeader
                        drivesSection
                        workspaceSection
                        toolsSection
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 14)
                    .padding(.bottom, 14)
                }

                Rectangle()
                    .fill(theme.hairline)
                    .frame(height: 1)

                hardwareAndSettingsFooter
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
            }
            .frame(width: 230)
        }
        .frame(width: 230)
        .layoutPriority(2)
        .clipped()
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(theme.hairline)
                .frame(width: 1)
        }
    }

    // MARK: - Brand Header with Anodized Tachometer Emblem

    private var brandHeader: some View {
        HStack(spacing: 9) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.06, green: 0.09, blue: 0.16), Color(red: 0.12, green: 0.17, blue: 0.24)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 28, height: 28)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                    )
                Image(systemName: "gauge.with.needle.fill")
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [theme.emeraldOk, Color(red: 0.04, green: 0.72, blue: 0.96)],
                            startPoint: .bottomLeading,
                            endPoint: .topTrailing
                        )
                    )
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 5) {
                    Text("PulseDisk")
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Text("v\(PulseDiskVersion.current)")
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }
                Text("Apple Silicon SSD Utility")
                    .font(.system(size: 9.8))
                    .foregroundColor(theme.secondaryText)
            }

            Spacer()
        }
        .padding(.horizontal, 3)
    }

    // MARK: - Physical Drives

    private var drivesSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("PHYSICAL DRIVES")

            ForEach(viewModel.liveHardwareDrives) { drive in
                let isSel = (viewModel.selectedDrive?.diskIdentity == drive.diskIdentity)
                let badge = drive.ssdLifetimeLeftPercent.map { "\($0)%" } ?? "\(drive.overallHealthRating)%"
                AppleMusicRailRow(
                    title: drive.volumeName,
                    subtitle: "\(drive.model) · \(drive.bsdName)",
                    icon: drive.isInternal ? "internaldrive.fill" : "externaldrive.fill",
                    iconColor: theme.tierColor(drive.overallHealthTier),
                    badgeText: badge,
                    badgeColor: theme.tierColor(drive.overallHealthTier),
                    isSelected: isSel,
                    theme: theme
                ) {
                    viewModel.selectedDriveID = drive.diskIdentity
                }
            }
        }
    }

    // MARK: - 4 Core Workspaces

    private var workspaceSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            sectionHeader("WORKSPACE")

            ForEach(DashboardSection.allCases) { sec in
                let isSel = (viewModel.activeSection == sec)
                AppleMusicRailRow(
                    title: sec.rawValue,
                    icon: sec.icon,
                    iconColor: isSel ? theme.systemBlueAccent : theme.secondaryText,
                    shortcut: "⌘\(sec.shortcutDigit)",
                    isSelected: isSel,
                    theme: theme
                ) {
                    viewModel.activeSection = sec
                }
            }
        }
    }

    // MARK: - Utility Tools

    private var toolsSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            sectionHeader("UTILITIES")

            AppleMusicRailRow(
                title: "Refresh Telemetry",
                icon: "arrow.clockwise",
                iconColor: theme.emeraldOk,
                shortcut: "⌘R",
                isSpinning: viewModel.isRefreshing,
                theme: theme
            ) {
                viewModel.refreshTelemetry(recordToHistory: false, showToast: true)
            }

            AppleMusicRailRow(
                title: "Log Wear Snapshot",
                icon: "clock.badge.checkmark",
                iconColor: theme.systemBlueAccent,
                shortcut: "⌘S",
                theme: theme
            ) {
                viewModel.logManualSnapshot()
            }

            AppleMusicRailRow(
                title: "Decode smartctl…",
                icon: "terminal",
                iconColor: theme.amberWarn,
                shortcut: "⌘I",
                theme: theme
            ) {
                viewModel.isShowingSmartctlSheet = true
            }

            AppleMusicRailRow(
                title: "Export Report (.md)…",
                icon: "square.and.arrow.down",
                iconColor: theme.secondaryText,
                shortcut: "⌘E",
                theme: theme
            ) {
                viewModel.exportDiagnosticReportToDisk()
            }
        }
    }

    // MARK: - Hardware Chip + Settings Footer

    private var hardwareAndSettingsFooter: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle()
                    .fill(theme.emeraldOk)
                    .frame(width: 6.5, height: 6.5)
                Text(viewModel.runtime?.chipBrand ?? "Apple Silicon")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(theme.primaryText)
                    .lineLimit(1)
                Spacer()
                Text("smartctl 7.5")
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .foregroundColor(theme.secondaryText)
            }

            Button {
                viewModel.openSettings(tab: .generalAndWidget)
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Settings, Top Bar & About")
                        .font(.system(size: 11, weight: .semibold))
                    Spacer()
                    Text("⌘,")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }
                .foregroundColor(theme.primaryText)
                .padding(.horizontal, 9)
                .padding(.vertical, 6.5)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.subtleTrackFill))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .tracking(0.5)
            .foregroundColor(theme.sectionHeaderText)
            .padding(.leading, 8)
            .padding(.bottom, 2)
    }
}
