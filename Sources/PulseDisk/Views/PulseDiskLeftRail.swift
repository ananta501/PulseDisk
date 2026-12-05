import AppKit
import PulseDiskCore
import SwiftUI

/// Zone 1 of the 3-Zone Frosted Atelier (Matched to Wnapper's AppleMusicLeftRail):
/// Houses Brand + Theme Gear (`⌘,`), Monitor/Simulator Mode Switcher, Physical Drives,
/// Video Reference Benchmarks, Read-Only Diagnostic Actions, and Read-Only Safety Lock Footer.
struct PulseDiskLeftRail: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        ZStack {
            VisualEffectSurface(material: .sidebar, blendingMode: .behindWindow)
            theme.leftRailTint

            VStack(alignment: .leading, spacing: 0) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 14) {
                        brandAndSettingsHeader
                        focusModeSwitcher
                        liveDrivesSection
                        if !viewModel.referenceBenchmarkDrives.isEmpty {
                            referenceBenchmarksSection
                        }
                        diagnosticActionsSection
                        smartmontoolsStatusCard
                    }
                    .padding(.horizontal, 11)
                    .padding(.top, 10)
                    .padding(.bottom, 12)
                }

                Rectangle()
                    .fill(theme.hairline)
                    .frame(height: 1)

                safetyGuaranteeFooter
                    .padding(.horizontal, 11)
                    .padding(.vertical, 9)
            }
            .frame(width: 222)
        }
        .frame(width: 222)
        .layoutPriority(2)
        .clipped()
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(theme.hairline)
                .frame(width: 1)
        }
    }

    // MARK: - Brand + Settings Header

    private var brandAndSettingsHeader: some View {
        HStack(spacing: 6) {
            HStack(spacing: 5.5) {
                Circle()
                    .fill(theme.brandAccent)
                    .frame(width: 7.5, height: 7.5)
                Text("PulseDisk")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Text("1.0")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(theme.secondaryText)
            }
            .padding(.leading, 4)

            Spacer()

            Button {
                viewModel.isShowingSettingsSheet = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: viewModel.preferences.themeMode.icon)
                        .font(.system(size: 10.5, weight: .semibold))
                    Image(systemName: "gearshape")
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundColor(theme.secondaryText)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(Capsule().fill(theme.subtleTrackFill))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("Settings & Appearance (\(viewModel.preferences.themeMode.menuTitle)) — ⌘,")
        }
    }

    // MARK: - Monitor vs. Simulator Switcher

    private var focusModeSwitcher: some View {
        HStack(spacing: 3) {
            ForEach(WorkspaceFocusMode.allCases) { mode in
                let active = (viewModel.focusMode == mode)
                Button {
                    viewModel.focusMode = mode
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: mode.icon)
                            .font(.system(size: 10, weight: .semibold))
                        Text(mode.rawValue)
                            .font(.system(size: 11, weight: active ? .semibold : .medium))
                    }
                    .foregroundColor(active ? (mode == .simulator ? .white : theme.primaryText) : theme.secondaryText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                            .fill(
                                active
                                    ? (mode == .simulator ? theme.brandAccent : theme.activeSegmentFill)
                                    : Color.clear
                            )
                            .shadow(color: active ? Color.black.opacity(theme.isDark ? 0.24 : 0.08) : .clear, radius: 2, y: 1)
                    )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help(mode == .simulator ? "Interactive What-If Daily Write & Lifespan Simulator" : "Live Read-Only Hardware Monitor")
            }
        }
        .padding(3)
        .background(RoundedRectangle(cornerRadius: 8.5, style: .continuous).fill(theme.subtleTrackFill))
    }

    // MARK: - Live Hardware Drives

    private var liveDrivesSection: some View {
        VStack(alignment: .leading, spacing: 3) {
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

    // MARK: - Created Tech Video Reference Benchmarks

    private var referenceBenchmarksSection: some View {
        VStack(alignment: .leading, spacing: 3) {
            sectionHeader("VIDEO BENCHMARKS")

            ForEach(viewModel.referenceBenchmarkDrives) { ref in
                let isSel = (viewModel.selectedDrive?.diskIdentity == ref.diskIdentity)
                let tbw = ref.totalBytesWritten.map { StorageFormatter.bytes($0, decimals: 0) } ?? ""
                AppleMusicRailRow(
                    title: ref.bsdName == "ref0" ? "M1 Air 256GB (1 Yr)" : "MacBook Pro 4TB",
                    subtitle: "Video Sample · \(tbw) written",
                    icon: "play.rectangle.fill",
                    iconColor: theme.systemBlueAccent,
                    badgeText: ref.percentageUsed.map { "\($0)% used" },
                    badgeColor: theme.systemBlueAccent,
                    isSelected: isSel,
                    theme: theme
                ) {
                    viewModel.selectedDriveID = ref.diskIdentity
                }
            }
        }
    }

    // MARK: - Read-Only Diagnostic Actions

    private var diagnosticActionsSection: some View {
        VStack(alignment: .leading, spacing: 2) {
            sectionHeader("READ-ONLY DIAGNOSTICS")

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
                title: "Copy Markdown Report",
                icon: "doc.on.clipboard",
                iconColor: theme.secondaryText,
                shortcut: "⇧⌘C",
                theme: theme
            ) {
                viewModel.copyMarkdownReportToClipboard()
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

    // MARK: - smartmontools Collector Status Card

    private var smartmontoolsStatusCard: some View {
        let installedPath = viewModel.runtime?.smartctlPath
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Circle()
                    .fill(installedPath != nil ? theme.emeraldOk : theme.amberWarn)
                    .frame(width: 6.5, height: 6.5)
                Text(installedPath != nil ? "smartmontools Active" : "IOKit Native Mode")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(theme.primaryText)
            }

            Text(
                installedPath != nil
                    ? "Dual-verified via `\(installedPath!)` (`--json=c` read-only) + Apple IOKit."
                    : "Reading Apple IOKit & kernel stats directly. Optional: install `smartmontools` for USB bridge probing."
            )
            .font(.system(size: 9.8))
            .foregroundColor(theme.secondaryText)
            .fixedSize(horizontal: false, vertical: true)

            if installedPath == nil {
                Button {
                    viewModel.copyBrewInstallSmartmontools()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 9.5, weight: .semibold))
                        Text("Copy `brew install`")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundColor(theme.systemBlueAccent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4.5)
                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(theme.subtleTrackFill))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(9)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.flatCardFill))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
    }

    // MARK: - Strictly Read-Only Safety Footer

    private var safetyGuaranteeFooter: some View {
        HStack(spacing: 7) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(theme.emeraldOk)

            VStack(alignment: .leading, spacing: 1) {
                Text("100% Read-Only Guard")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(theme.primaryText)
                Text("Zero disk writes · 100% Free")
                    .font(.system(size: 9.5))
                    .foregroundColor(theme.secondaryText)
            }
            Spacer(minLength: 0)
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .tracking(0.5)
            .foregroundColor(theme.sectionHeaderText)
            .padding(.leading, 6)
            .padding(.bottom, 2)
    }
}
