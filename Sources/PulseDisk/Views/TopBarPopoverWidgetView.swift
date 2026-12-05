import AppKit
import PulseDiskCore
import SwiftUI

// MARK: - Stats-Inspired 2-Line Stacked Menu Bar Status Image Renderer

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
        let healthStr = "\(drive.overallHealthRating)%"
        let lifeStr = drive.ssdLifetimeLeftPercent.map { "\($0)%" } ?? healthStr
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

    /// Draws a crisp template NSImage with stacked `TOP LABEL / BOLD VALUE` layout matching macOS `Stats` top bar items.
    static func renderTemplateStatusImage(columns: [StackedColumn]) -> NSImage? {
        guard !columns.isEmpty else {
            let img = NSImage(systemSymbolName: "internaldrive.fill", accessibilityDescription: "PulseDisk")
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
                (col.topLabel as NSString).draw(
                    at: NSPoint(x: x, y: 11.5),
                    withAttributes: topAttrs
                )
                (col.bottomValue as NSString).draw(
                    at: NSPoint(x: x, y: 0.5),
                    withAttributes: botAttrs
                )
                x += w + colSpacing
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}

// MARK: - Interactive Mac Top Bar Popover Widget (Inspired by `Stats` Sensors Popover)

struct TopBarPopoverWidgetView: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let onClosePopover: () -> Void

    var body: some View {
        let theme = StudioTheme(isDark: true)
        let drive = viewModel.liveHardwareDrives.first ?? viewModel.selectedDrive
        let proj = viewModel.currentProjection

        VStack(spacing: 12) {
            // Top Header: Bars Icon · Title · Open Studio (`⌘`) & Settings
            HStack {
                Image(systemName: "chart.bar.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.65))

                Spacer()

                Text("SSD & NAND")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white.opacity(0.95))

                Spacer()

                HStack(spacing: 8) {
                    Button {
                        onClosePopover()
                        viewModel.onPresentMainWindowRequested?()
                    } label: {
                        Image(systemName: "command")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white.opacity(0.72))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("Open PulseDisk Studio Window")

                    Button {
                        onClosePopover()
                        viewModel.activeSettingsTab = .generalAndWidget
                        viewModel.isShowingSettingsSheet = true
                        viewModel.onPresentMainWindowRequested?()
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 12, weight: .semibold))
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

            if let drive {
                // Section 1: Progress Bars (Health, Life Left, Storage Used)
                sectionDividerTitle("Health & Capacity")

                VStack(spacing: 10) {
                    popoverBarRow(
                        label: "Health",
                        percent: drive.overallHealthRating,
                        barColor: theme.tierColor(drive.overallHealthTier)
                    )
                    popoverBarRow(
                        label: "Life left",
                        percent: drive.ssdLifetimeLeftPercent ?? drive.overallHealthRating,
                        barColor: theme.emeraldOk
                    )
                    let usedPct = max(0, min(100, Int((100.0 - drive.freeSpacePercent).rounded())))
                    popoverBarRow(
                        label: "SSD used",
                        percent: usedPct,
                        barColor: usedPct >= 85 ? theme.amberWarn : theme.systemBlueAccent
                    )

                    // Quick Action Pill Bar (matching Automatic / Manual pill bar in Stats)
                    HStack(spacing: 6) {
                        HStack(spacing: 2) {
                            Button {
                                viewModel.refreshTelemetry(recordToHistory: false, showToast: false)
                            } label: {
                                Text("Refresh Now")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.white.opacity(0.22)))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()

                            Button {
                                onClosePopover()
                                viewModel.activeSection = .trajectory
                                viewModel.onPresentMainWindowRequested?()
                            } label: {
                                Text("Trajectory")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundColor(.white.opacity(0.78))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 5)
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                        .padding(2)
                        .background(RoundedRectangle(cornerRadius: 7.5, style: .continuous).fill(Color.white.opacity(0.08)))

                        Button {
                            viewModel.copyHealthCardPNGToClipboard()
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.white.opacity(0.75))
                                .frame(width: 26, height: 26)
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("Copy 2x Retina SSD Health Card PNG")
                    }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.05)))

                // Section 2: Crisp Key-Value Telemetry List (matching Temperature list in Stats)
                sectionDividerTitle("Telemetry & Trajectory")

                VStack(spacing: 7) {
                    telemetryValueRow("Drive Model", value: drive.model)
                    telemetryValueRow("SMART Status", value: drive.overallHealthTier.displayTitle, valueColor: theme.tierColor(drive.overallHealthTier))
                    telemetryValueRow("NAND / Drive Temp", value: drive.temperatureCelsius.map { "\($0).0°C" } ?? "N/A")
                    telemetryValueRow(
                        "Total Written (TBW)",
                        value: drive.totalBytesWritten.map { StorageFormatter.bytes($0) } ?? StorageFormatter.bytes(drive.bootBytesWritten)
                    )
                    telemetryValueRow(
                        "Daily Write Pace",
                        value: StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)
                    )
                    telemetryValueRow(
                        "100% Wear Horizon",
                        value: proj.ratedRemainingYears.map { StorageFormatter.years($0) } ?? StorageFormatter.years(proj.industryRemainingYears)
                    )
                    telemetryValueRow(
                        "2 PB+ Flash Ceiling",
                        value: StorageFormatter.years(proj.enduranceCeilingRemainingYears)
                    )
                    telemetryValueRow(
                        "Free Headroom",
                        value: "\(StorageFormatter.bytes(drive.availableCapacityBytes)) (\(String(format: "%.0f%%", drive.freeSpacePercent)))"
                    )
                    if let rt = viewModel.runtime {
                        telemetryValueRow("Unified RAM Swap", value: StorageFormatter.bytes(rt.swapUsedBytes))
                    }
                }
                .padding(.horizontal, 4)
            }

            Divider().overlay(Color.white.opacity(0.10))

            // Footer Actions
            HStack {
                Button {
                    viewModel.preferences.enableTopBarWidget = false
                    onClosePopover()
                    viewModel.onPresentMainWindowRequested?()
                } label: {
                    Text("Hide Top Bar Icon")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.58))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Spacer()

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Text("Quit PulseDisk")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(theme.brandAccent)
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
        }
        .padding(14)
        .frame(width: 308)
        .background(Color(red: 0.11, green: 0.115, blue: 0.13))
        .preferredColorScheme(.dark)
    }

    private func sectionDividerTitle(_ text: String) -> some View {
        HStack(spacing: 8) {
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.45))
                .fixedSize()
            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)
        }
    }

    private func popoverBarRow(label: String, percent: Int, barColor: Color) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundColor(.white.opacity(0.92))
                .frame(width: 72, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.14))
                    Capsule()
                        .fill(barColor)
                        .frame(width: max(6, geo.size.width * CGFloat(max(0, min(100, percent))) / 100.0))
                }
            }
            .frame(height: 7)

            Text("\(percent)%")
                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                .foregroundColor(.white.opacity(0.95))
                .frame(width: 42, alignment: .trailing)
        }
        .frame(height: 18)
    }

    private func telemetryValueRow(_ label: String, value: String, valueColor: Color = .white.opacity(0.95)) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(.white.opacity(0.68))
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundColor(valueColor)
                .lineLimit(1)
        }
    }
}
