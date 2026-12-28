import AppKit
import PulseDiskCore
import SwiftUI

// MARK: - 2-Line Stacked Mac Top Bar Status Image Renderer

@MainActor
enum TopBarStatusRenderer {
    struct StackedColumn {
        let topLabel: String
        let bottomValue: String
    }

    static func columns(
        style: MenuBarMetricStyle,
        drive: DriveSnapshot?,
        projection: LifespanProjection?
    ) -> [StackedColumn] {
        guard let drive else {
            return [StackedColumn(topLabel: "SSD", bottomValue: "--")]
        }

        let usedPct = max(0, min(100, Int((100.0 - drive.freeSpacePercent).rounded())))
        let healthStr = drive.overallHealthTier == .unknown ? "N/A" : "\(drive.overallHealthRating)%"
        let lifeStr = drive.ssdLifetimeLeftPercent.map { "\($0)%" } ?? "N/A"
        let tempStr = drive.temperatureCelsius.map { "\($0)°C" } ?? "--°C"
        let paceStr: String = {
            guard let proj = projection else { return "--" }
            let gb = proj.effectiveBytesPerDay / 1_000_000_000.0
            return gb >= 10 ? String(format: "%.0fG/d", gb) : String(format: "%.1fG/d", gb)
        }()

        switch style {
        case .stackedSSDUsed:
            return [StackedColumn(topLabel: "SSD", bottomValue: "\(usedPct)%")]
        case .stackedSSDHealth:
            return [StackedColumn(topLabel: "SSD", bottomValue: healthStr)]
        case .stackedLifeLeft:
            return [StackedColumn(topLabel: "LIFE", bottomValue: lifeStr)]
        case .stackedNANDTemp:
            return [StackedColumn(topLabel: "NAND", bottomValue: tempStr)]
        case .stackedDailyPace:
            return [StackedColumn(topLabel: "WRITE", bottomValue: paceStr)]
        case .dualSSDAndTemp:
            return [
                StackedColumn(topLabel: "SSD", bottomValue: "\(usedPct)%"),
                StackedColumn(topLabel: "NAND", bottomValue: tempStr)
            ]
        case .iconOnly:
            return []
        }
    }

    static func renderTemplateStatusImage(columns: [StackedColumn]) -> NSImage? {
        guard !columns.isEmpty else {
            let img = NSImage(systemSymbolName: "internaldrive", accessibilityDescription: "PulseDisk")
            img?.isTemplate = true
            return img
        }

        let topFont = NSFont.systemFont(ofSize: 8.0, weight: .semibold)
        let botFont = NSFont.monospacedDigitSystemFont(ofSize: 11.0, weight: .bold)

        let topAttrs: [NSAttributedString.Key: Any] = [
            .font: topFont,
            .foregroundColor: NSColor.black.withAlphaComponent(0.78)
        ]
        let botAttrs: [NSAttributedString.Key: Any] = [
            .font: botFont,
            .foregroundColor: NSColor.black
        ]

        let colSpacing: CGFloat = 10
        let hPad: CGFloat = 3
        let height: CGFloat = 22

        var colWidths: [CGFloat] = []
        for col in columns {
            let tw = (col.topLabel as NSString).size(withAttributes: topAttrs).width
            let bw = (col.bottomValue as NSString).size(withAttributes: botAttrs).width
            colWidths.append(ceil(max(tw, bw)))
        }

        let totalWidth = colWidths.reduce(0, +) + CGFloat(max(0, columns.count - 1)) * colSpacing + hPad * 2
        let size = NSSize(width: max(28, totalWidth), height: height)

        let image = NSImage(size: size, flipped: false) { _ in
            var x = hPad
            for (idx, col) in columns.enumerated() {
                let w = colWidths[idx]
                (col.topLabel as NSString).draw(at: NSPoint(x: x, y: 11.5), withAttributes: topAttrs)
                (col.bottomValue as NSString).draw(at: NSPoint(x: x, y: 0.5), withAttributes: botAttrs)
                x += w + colSpacing
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}

// MARK: - Adaptive Dark & Light Interactive Mac Top Bar Popover Widget

private enum PopoverWidgetTab: String, CaseIterable, Identifiable {
    case health = "Health"
    case lifespan = "Lifespan"
    case speed = "Speed"

    var id: String { rawValue }
}

private final class PopoverTabBox: ObservableObject {
    @Published var selectedTab: PopoverWidgetTab = .health
    @Published var selectedDriveID: String? = nil
}

struct TopBarPopoverWidgetView: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let onClosePopover: () -> Void
    @StateObject private var tabBox = PopoverTabBox()

    var body: some View {
        let theme = StudioTheme(isDark: viewModel.effectiveIsDark)
        let liveDrives = viewModel.drives.filter { $0.source != .smartctlPasted }
        let drive = liveDrives.first(where: { $0.diskIdentity == tabBox.selectedDriveID }) ?? viewModel.primaryHardwareDrive
        let proj: LifespanProjection? = drive.map { d in
            LifespanProjector.project(
                snapshot: d,
                historyForDisk: viewModel.historySnapshots.filter { $0.diskIdentity == d.diskIdentity },
                runtime: viewModel.runtime,
                userOwnedDaysOverride: viewModel.preferences.useCustomOwnedDays ? viewModel.preferences.customOwnedDays : nil,
                customDailyWriteGBOverride: viewModel.preferences.useScenarioWriteOverride ? viewModel.preferences.scenarioWriteGBPerDay : nil,
                customRatedTBWOverrideTB: viewModel.preferences.useCustomRatedTBW ? viewModel.preferences.customRatedTBW : nil
            )
        } ?? viewModel.primaryHardwareProjection

        VStack(spacing: 12) {
            // Header: Centered Square 3-NAND Logo · Title · Open App & Settings
            HStack {
                PulseDiskLogoMark(size: 20)

                Spacer()

                Text("PulseDisk SSD")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(theme.primaryText)

                Spacer()

                HStack(spacing: 8) {
                    Button {
                        onClosePopover()
                        DispatchQueue.main.async {
                            viewModel.onPresentMainWindowRequested?()
                        }
                    } label: {
                        Image(systemName: "macwindow")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(theme.primaryText.opacity(0.76))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("Open PulseDisk Window")

                    Button {
                        onClosePopover()
                        DispatchQueue.main.async {
                            viewModel.openSettings(tab: .generalAndWidget)
                            viewModel.onPresentMainWindowRequested?()
                        }
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(4.5)
                            .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(theme.systemBlueAccent))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("Top Bar Widget & PulseDisk Settings (⌘,)")
                }
            }
            .padding(.top, 2)

            // Quick Drive Switcher (shown when 2+ live drives are connected)
            if liveDrives.count > 1 {
                HStack(spacing: 6) {
                    ForEach(liveDrives.prefix(3)) { d in
                        let isCurrent = d.diskIdentity == drive?.diskIdentity
                        Button {
                            withAnimation(.easeInOut(duration: 0.14)) {
                                tabBox.selectedDriveID = d.diskIdentity
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: d.isInternal ? "internaldrive" : "externaldrive")
                                    .font(.system(size: 10, weight: .medium))
                                Text(d.volumeName)
                                    .font(.system(size: 11, weight: isCurrent ? .semibold : .medium))
                                    .lineLimit(1)
                            }
                            .foregroundColor(isCurrent ? theme.signalMint : theme.secondaryText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule().fill(
                                    isCurrent
                                        ? theme.signalMint.opacity(theme.isDark ? 0.18 : 0.12)
                                        : theme.subtleTrackFill
                                )
                            )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                    Spacer(minLength: 0)
                    if let d = drive, !d.isInternal, d.mountPath != nil {
                        Button {
                            viewModel.safelyEjectExternalDrive(d)
                            tabBox.selectedDriveID = nil
                        } label: {
                            Image(systemName: "eject.fill")
                                .font(.system(size: 10.5))
                                .foregroundColor(theme.secondaryText)
                                .padding(5)
                                .background(Circle().fill(theme.subtleTrackFill))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("Safely eject \(d.volumeName)")
                    }
                }
            }

            // Full-Width Native macOS 26 Liquid Glass Pill Tabs (Fallback on macOS 13–15)
            LiquidGlassToolbarGroup(isDark: theme.isDark, spacing: 6) {
                ForEach(PopoverWidgetTab.allCases) { tab in
                    LiquidGlassPillButton(
                        title: tab.rawValue,
                        isPrimary: tabBox.selectedTab == tab,
                        theme: theme
                    ) {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            tabBox.selectedTab = tab
                        }
                    }
                }
            }

            if let drive {
                switch tabBox.selectedTab {
                case .health:
                    popoverHealthSection(drive: drive, theme: theme)
                case .lifespan:
                    popoverLifespanSection(drive: drive, proj: proj, theme: theme)
                case .speed:
                    popoverSpeedSection(drive: drive, theme: theme)
                }
            }

            Divider().overlay(theme.hairline)

            HStack {
                Button {
                    viewModel.refreshTelemetry(recordToHistory: false, showToast: false)
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(theme.secondaryText)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Spacer()

                Button {
                    viewModel.preferences.enableTopBarWidget = false
                    onClosePopover()
                } label: {
                    Text("Hide Icon")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(theme.secondaryText)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Text("·").foregroundColor(theme.secondaryText.opacity(0.45))

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Text("Quit")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(theme.brandAccent)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(14)
        .frame(width: 312)
        .background(
            ZStack {
                if !ProcessInfo.processInfo.arguments.contains("--capture-screenshots") {
                    VisualEffectSurface(material: .popover, blendingMode: .behindWindow)
                }
                theme.isDark
                    ? Color(red: 0.08, green: 0.10, blue: 0.12).opacity(0.42)
                    : Color.white.opacity(0.45)
            }
        )
        .preferredColorScheme(viewModel.effectiveColorScheme)
    }

    private func popoverHealthSection(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let usedPct = max(0, min(100, Int((100.0 - drive.freeSpacePercent).rounded())))
        let healthPct: Int? = drive.overallHealthTier == .unknown ? nil : drive.overallHealthRating
        let lifePct: Int? = drive.ssdLifetimeLeftPercent
        let usedKnownPct: Int? = drive.hasKnownFreeSpace ? usedPct : nil
        return VStack(spacing: 10) {
            VStack(spacing: 9) {
                popoverBarRow(label: "Health", percent: healthPct, barColor: theme.tierColor(drive.overallHealthTier), theme: theme)
                popoverBarRow(label: "Life left", percent: lifePct, barColor: theme.emeraldOk, theme: theme)
                popoverBarRow(label: "SSD used", percent: usedKnownPct, barColor: usedPct >= 85 ? theme.amberWarn : theme.systemBlueAccent, theme: theme)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))

            VStack(spacing: 7) {
                telemetryValueRow("Drive Model", value: drive.model, theme: theme)
                telemetryValueRow("SMART Status", value: drive.overallHealthTier.displayTitle, valueColor: theme.tierColor(drive.overallHealthTier), theme: theme)
                telemetryValueRow("NAND / Drive Temp", value: drive.temperatureCelsius.map { "\($0) °C" } ?? "N/A", theme: theme)
                telemetryValueRow("Available Spare", value: drive.availableSparePercent.map { "\($0)%" } ?? "N/A", theme: theme)
                telemetryValueRow("Free Headroom", value: drive.hasKnownFreeSpace ? "\(StorageFormatter.bytes(drive.availableCapacityBytes)) (\(String(format: "%.0f%%", drive.freeSpacePercent)))" : "Not mounted", theme: theme)
                if let rt = viewModel.runtime {
                    telemetryValueRow("Unified RAM Swap", value: StorageFormatter.bytes(rt.swapUsedBytes), theme: theme)
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func popoverLifespanSection(drive: DriveSnapshot, proj: LifespanProjection?, theme: StudioTheme) -> some View {
        let hasWearOrTBW = drive.percentageUsed != nil || drive.totalBytesWritten != nil
        return VStack(spacing: 10) {
            if !hasWearOrTBW {
                VStack(alignment: .leading, spacing: 5) {
                    Text("S.M.A.R.T. TELEMETRY")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(theme.sectionHeaderText)
                    Text(drive.isInternal ? "Wear data unavailable" : "Unavailable over USB")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(theme.primaryText)
                    Text(
                        drive.isInternal
                            ? "This drive does not expose S.M.A.R.T. wear or lifetime write counters."
                            : "macOS blocks S.M.A.R.T. pass-through on most USB bridges. Thunderbolt enclosures expose full NVMe wear automatically."
                    )
                        .font(.system(size: 11))
                        .foregroundColor(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
            } else if let proj {
                let primaryYrs = proj.ratedRemainingYears ?? proj.industryRemainingYears
                VStack(alignment: .leading, spacing: 4) {
                    Text("ESTIMATED REMAINING LIFESPAN")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(theme.sectionHeaderText)
                    Text(StorageFormatter.years(primaryYrs))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(theme.signalMint)
                    Text("At \(StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)) · \(StorageFormatter.bytes(proj.annualProjectedWriteBytes))/yr")
                        .font(.system(size: 11))
                        .foregroundColor(theme.secondaryText)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))

                VStack(spacing: 7) {
                    telemetryValueRow("Total Written (TBW)", value: drive.totalBytesWritten.map { StorageFormatter.bytes($0) } ?? (drive.bootBytesWritten > 0 ? StorageFormatter.bytes(drive.bootBytesWritten) : "N/A"), theme: theme)
                    telemetryValueRow("Expected TBW Budget", value: "\(StorageFormatter.bytes(proj.expectedTBWBytes, decimals: 0)) (\(StorageFormatter.bytes(proj.remainingTBWBytes, decimals: 0)) left)", theme: theme)
                    telemetryValueRow("Daily Pace · DWPD", value: "\(StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay))\(proj.dwpd.map { String(format: " · %.2f", $0) } ?? "")", theme: theme)
                    telemetryValueRow("100% Rated Horizon", value: StorageFormatter.years(primaryYrs), theme: theme)
                    telemetryValueRow("Extended Flash Ceiling", value: StorageFormatter.years(proj.enduranceCeilingRemainingYears), theme: theme)
                }
                .padding(.horizontal, 4)
            }

            Button {
                onClosePopover()
                DispatchQueue.main.async {
                    viewModel.activeSection = .health
                    viewModel.onPresentMainWindowRequested?()
                }
            } label: {
                Text("Open Health & Lifespan →")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(theme.signalMint)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(theme.signalMint.opacity(theme.isDark ? 0.16 : 0.12)))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
    }

    private func popoverSpeedSection(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        VStack(spacing: 10) {
            if let res = viewModel.lastBenchmarkResult {
                VStack(spacing: 7) {
                    telemetryValueRow("Sequential Write", value: String(format: "%.1f MB/s", res.sequentialWriteMBps), valueColor: theme.signalMint, theme: theme)
                    telemetryValueRow("Sequential Read", value: String(format: "%.1f MB/s", res.sequentialReadMBps), valueColor: theme.systemBlueAccent, theme: theme)
                    telemetryValueRow("4K Random Write", value: String(format: "%.1f MB/s", res.random4KWriteMBps), theme: theme)
                    telemetryValueRow("4K Random Read", value: String(format: "%.1f MB/s", res.random4KReadMBps), theme: theme)
                    telemetryValueRow("Target Volume", value: res.targetVolumeName, theme: theme)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
            } else {
                Text("No disk speed test has been run in this session yet. Passive monitoring never writes to your SSD.")
                    .font(.system(size: 11.5))
                    .foregroundColor(theme.secondaryText)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
            }

            Button {
                onClosePopover()
                DispatchQueue.main.async {
                    viewModel.activeSection = .speedTest
                    viewModel.onPresentMainWindowRequested?()
                }
            } label: {
                Text("Open Speed Test & How Fast? →")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6.5)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [Color(red: 0.90, green: 0.28, blue: 0.11), Color(red: 0.97, green: 0.55, blue: 0.14)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                    )
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
    }

    private func popoverBarRow(label: String, percent: Int?, barColor: Color, theme: StudioTheme) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(theme.primaryText)
                .frame(width: 68, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10))
                    if let percent {
                        Capsule()
                            .fill(barColor)
                            .frame(width: max(6, geo.size.width * CGFloat(max(0, min(100, percent))) / 100.0))
                    }
                }
            }
            .frame(height: 7)

            Text(percent.map { "\($0)%" } ?? "N/A")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundColor(percent != nil ? theme.primaryText : theme.secondaryText)
                .frame(width: 40, alignment: .trailing)
        }
        .frame(height: 18)
    }

    private func telemetryValueRow(_ label: String, value: String, valueColor: Color? = nil, theme: StudioTheme) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundColor(theme.secondaryText)
            Spacer()
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundColor(valueColor ?? theme.primaryText)
                .lineLimit(1)
        }
    }
}

/// Clean 2x Retina showcase view of the macOS Top Bar 2-line stacked widget + open Popover
/// (used by `--capture-screenshots` for GitHub README documentation).
struct TopBarWidgetShowcaseView: View {
    @ObservedObject var viewModel: PulseDiskViewModel

    var body: some View {
        let drive = viewModel.primaryHardwareDrive
        let cols = TopBarStatusRenderer.columns(
            style: .dualSSDAndTemp,
            drive: drive,
            projection: viewModel.primaryHardwareProjection
        )

        ZStack(alignment: .top) {
            // Subtle macOS Plum-Orange ambient wallpaper backdrop
            LinearGradient(
                colors: [
                    Color(red: 0.16, green: 0.08, blue: 0.17),
                    Color(red: 0.27, green: 0.12, blue: 0.24),
                    Color(red: 0.22, green: 0.11, blue: 0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            VStack(spacing: 12) {
                // Simulated macOS Top Menu Bar Strip showing the live 2-line stacked widget
                HStack(spacing: 14) {
                    Spacer()

                    HStack(spacing: 9) {
                        ForEach(Array(cols.enumerated()), id: \.offset) { _, col in
                            VStack(alignment: .leading, spacing: -1) {
                                Text(col.topLabel)
                                    .font(.system(size: 8.5, weight: .semibold))
                                    .foregroundColor(.white.opacity(0.78))
                                Text(col.bottomValue)
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.white.opacity(0.20))
                    )

                    Image(systemName: "wifi")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.white.opacity(0.85))
                    Image(systemName: "battery.100")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.85))
                    Text("Sun 10:00 PM")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.92))
                }
                .padding(.horizontal, 18)
                .frame(height: 32)
                .background(Color.black.opacity(0.35))

                // Real Interactive TopBarPopoverWidgetView
                TopBarPopoverWidgetView(viewModel: viewModel, onClosePopover: {})
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(viewModel.effectiveIsDark
                                  ? Color(red: 0.12, green: 0.13, blue: 0.16).opacity(0.96)
                                  : Color(red: 0.97, green: 0.97, blue: 0.98).opacity(0.97))
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.white.opacity(viewModel.effectiveIsDark ? 0.14 : 0.65), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.38), radius: 24, y: 10)
                    .padding(.bottom, 26)
            }
        }
        .frame(width: 480, height: 540)
    }
}
