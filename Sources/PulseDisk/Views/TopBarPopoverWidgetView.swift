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

// MARK: - Interactive Mac Top Bar Popover Widget (In-Place Tab Switching!)

private enum PopoverWidgetTab: String, CaseIterable, Identifiable {
    case health = "Health"
    case lifespan = "Lifespan"
    case speed = "Speed"

    var id: String { rawValue }
}

private final class PopoverTabBox: ObservableObject {
    @Published var selectedTab: PopoverWidgetTab = .health
}

struct TopBarPopoverWidgetView: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let onClosePopover: () -> Void
    @StateObject private var tabBox = PopoverTabBox()

    var body: some View {
        let theme = StudioTheme(isDark: true)
        let drive = viewModel.primaryHardwareDrive
        let proj = viewModel.primaryHardwareProjection

        VStack(spacing: 12) {
            // Header: Stacked-NAND Pulse Logo · Title · Open App & Settings
            HStack {
                PulseDiskLogoMark(size: 20)

                Spacer()

                Text("PulseDisk SSD")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundColor(.white.opacity(0.95))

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
                            .foregroundColor(.white.opacity(0.76))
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

            // In-Place Segmented Switcher (Never Closes Popover Unexpectedly!)
            HStack(spacing: 2) {
                ForEach(PopoverWidgetTab.allCases) { tab in
                    let active = (tabBox.selectedTab == tab)
                    Button {
                        tabBox.selectedTab = tab
                    } label: {
                        Text(tab.rawValue)
                            .font(.system(size: 11, weight: active ? .semibold : .medium))
                            .foregroundColor(active ? .white : .white.opacity(0.68))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(active ? Color.white.opacity(0.22) : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
            .padding(2.5)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.08)))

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

            Divider().overlay(Color.white.opacity(0.10))

            HStack {
                Button {
                    viewModel.refreshTelemetry(recordToHistory: false, showToast: false)
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(.white.opacity(0.72))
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
                        .foregroundColor(.white.opacity(0.55))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()

                Text("·").foregroundColor(.white.opacity(0.3))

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
                VisualEffectSurface(material: .popover, blendingMode: .behindWindow)
                Color(red: 0.08, green: 0.10, blue: 0.12).opacity(0.55)
            }
        )
        .preferredColorScheme(.dark)
    }

    private func popoverHealthSection(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let usedPct = max(0, min(100, Int((100.0 - drive.freeSpacePercent).rounded())))
        return VStack(spacing: 10) {
            VStack(spacing: 9) {
                popoverBarRow(label: "Health", percent: drive.overallHealthRating, barColor: theme.tierColor(drive.overallHealthTier))
                popoverBarRow(label: "Life left", percent: drive.ssdLifetimeLeftPercent ?? drive.overallHealthRating, barColor: theme.emeraldOk)
                popoverBarRow(label: "SSD used", percent: usedPct, barColor: usedPct >= 85 ? theme.amberWarn : theme.systemBlueAccent)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.05)))

            VStack(spacing: 7) {
                telemetryValueRow("Drive Model", value: drive.model)
                telemetryValueRow("SMART Status", value: drive.overallHealthTier.displayTitle, valueColor: theme.tierColor(drive.overallHealthTier))
                telemetryValueRow("NAND / Drive Temp", value: drive.temperatureCelsius.map { "\($0) °C" } ?? "N/A")
                telemetryValueRow("Available Spare", value: drive.availableSparePercent.map { "\($0)%" } ?? "N/A")
                telemetryValueRow("Free Headroom", value: "\(StorageFormatter.bytes(drive.availableCapacityBytes)) (\(String(format: "%.0f%%", drive.freeSpacePercent)))")
                if let rt = viewModel.runtime {
                    telemetryValueRow("Unified RAM Swap", value: StorageFormatter.bytes(rt.swapUsedBytes))
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func popoverLifespanSection(drive: DriveSnapshot, proj: LifespanProjection?, theme: StudioTheme) -> some View {
        VStack(spacing: 10) {
            if let proj {
                let primaryYrs = proj.ratedRemainingYears ?? proj.industryRemainingYears
                VStack(alignment: .leading, spacing: 4) {
                    Text("ESTIMATED REMAINING LIFESPAN")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundColor(.white.opacity(0.5))
                    Text(StorageFormatter.years(primaryYrs))
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(theme.emeraldOk)
                    Text("At \(StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)) · \(StorageFormatter.bytes(proj.annualProjectedWriteBytes))/yr")
                        .font(.system(size: 11))
                        .foregroundColor(.white.opacity(0.72))
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.05)))

                VStack(spacing: 7) {
                    telemetryValueRow("Total Written (TBW)", value: drive.totalBytesWritten.map { StorageFormatter.bytes($0) } ?? StorageFormatter.bytes(drive.bootBytesWritten))
                    telemetryValueRow("Daily Write Pace", value: StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay))
                    telemetryValueRow("100% Rated Horizon", value: StorageFormatter.years(primaryYrs))
                    telemetryValueRow("Extended Flash Ceiling", value: StorageFormatter.years(proj.enduranceCeilingRemainingYears))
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
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(theme.signalMint.opacity(0.14)))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
    }

    private func popoverSpeedSection(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        VStack(spacing: 10) {
            if let res = viewModel.lastBenchmarkResult {
                VStack(spacing: 7) {
                    telemetryValueRow("Sequential Write", value: String(format: "%.0f MB/s", res.sequentialWriteMBps), valueColor: theme.emeraldOk)
                    telemetryValueRow("Sequential Read", value: String(format: "%.0f MB/s", res.sequentialReadMBps), valueColor: theme.systemBlueAccent)
                    telemetryValueRow("4K Random Write", value: String(format: "%.1f MB/s", res.random4KWriteMBps))
                    telemetryValueRow("4K Random Read", value: String(format: "%.1f MB/s", res.random4KReadMBps))
                    telemetryValueRow("Target Volume", value: res.targetVolumeName)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.05)))
            } else {
                Text("No disk speed test has been run in this session yet. Passive monitoring never writes to your SSD.")
                    .font(.system(size: 11.5))
                    .foregroundColor(.white.opacity(0.68))
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.05)))
            }

            Button {
                onClosePopover()
                DispatchQueue.main.async {
                    viewModel.activeSection = .speedTest
                    viewModel.onPresentMainWindowRequested?()
                }
            } label: {
                Text("Open Speed Test & Results Table →")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(Color(red: 0.04, green: 0.14, blue: 0.09))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6.5)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(theme.signalMint))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
        }
    }

    private func popoverBarRow(label: String, percent: Int, barColor: Color) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white.opacity(0.92))
                .frame(width: 68, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.14))
                    Capsule()
                        .fill(barColor)
                        .frame(width: max(6, geo.size.width * CGFloat(max(0, min(100, percent))) / 100.0))
                }
            }
            .frame(height: 7)

            Text("\(percent)%")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundColor(.white.opacity(0.95))
                .frame(width: 40, alignment: .trailing)
        }
        .frame(height: 18)
    }

    private func telemetryValueRow(_ label: String, value: String, valueColor: Color = .white.opacity(0.95)) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundColor(.white.opacity(0.68))
            Spacer()
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                .foregroundColor(valueColor)
                .lineLimit(1)
        }
    }
}
