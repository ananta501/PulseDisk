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
}

struct TopBarPopoverWidgetView: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let onClosePopover: () -> Void
    @StateObject private var tabBox = PopoverTabBox()

    var body: some View {
        let theme = StudioTheme(isDark: viewModel.effectiveIsDark)
        let drive = viewModel.primaryHardwareDrive
        let proj = viewModel.primaryHardwareProjection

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

            // Liquid Glass Capsule Tab Switcher (Image 5 Language, Adaptive Dark & Light)
            HStack(spacing: 3) {
                ForEach(PopoverWidgetTab.allCases) { tab in
                    let active = (tabBox.selectedTab == tab)
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            tabBox.selectedTab = tab
                        }
                    } label: {
                        Text(tab.rawValue)
                            .font(.system(size: 11.5, weight: active ? .semibold : .regular))
                            .foregroundColor(active ? .white : theme.secondaryText)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5.5)
                            .background(
                                Capsule().fill(
                                    active
                                        ? AnyShapeStyle(
                                            LinearGradient(
                                                colors: [Color(red: 0.90, green: 0.28, blue: 0.11), Color(red: 0.97, green: 0.54, blue: 0.14)],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        : AnyShapeStyle(Color.clear)
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
            }
            .padding(3)
            .liquidGlass(isDark: theme.isDark, cornerRadius: 999)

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
                VisualEffectSurface(material: .popover, blendingMode: .behindWindow)
                theme.isDark
                    ? Color(red: 0.08, green: 0.10, blue: 0.12).opacity(0.42)
                    : Color.white.opacity(0.45)
            }
        )
        .preferredColorScheme(viewModel.effectiveColorScheme)
    }

    private func popoverHealthSection(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let usedPct = max(0, min(100, Int((100.0 - drive.freeSpacePercent).rounded())))
        return VStack(spacing: 10) {
            VStack(spacing: 9) {
                popoverBarRow(label: "Health", percent: drive.overallHealthRating, barColor: theme.tierColor(drive.overallHealthTier), theme: theme)
                popoverBarRow(label: "Life left", percent: drive.ssdLifetimeLeftPercent ?? drive.overallHealthRating, barColor: theme.emeraldOk, theme: theme)
                popoverBarRow(label: "SSD used", percent: usedPct, barColor: usedPct >= 85 ? theme.amberWarn : theme.systemBlueAccent, theme: theme)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))

            VStack(spacing: 7) {
                telemetryValueRow("Drive Model", value: drive.model, theme: theme)
                telemetryValueRow("SMART Status", value: drive.overallHealthTier.displayTitle, valueColor: theme.tierColor(drive.overallHealthTier), theme: theme)
                telemetryValueRow("NAND / Drive Temp", value: drive.temperatureCelsius.map { "\($0) °C" } ?? "N/A", theme: theme)
                telemetryValueRow("Available Spare", value: drive.availableSparePercent.map { "\($0)%" } ?? "N/A", theme: theme)
                telemetryValueRow("Free Headroom", value: "\(StorageFormatter.bytes(drive.availableCapacityBytes)) (\(String(format: "%.0f%%", drive.freeSpacePercent)))", theme: theme)
                if let rt = viewModel.runtime {
                    telemetryValueRow("Unified RAM Swap", value: StorageFormatter.bytes(rt.swapUsedBytes), theme: theme)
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
                    telemetryValueRow("Total Written (TBW)", value: drive.totalBytesWritten.map { StorageFormatter.bytes($0) } ?? StorageFormatter.bytes(drive.bootBytesWritten), theme: theme)
                    telemetryValueRow("Daily Write Pace", value: StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay), theme: theme)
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

    private func popoverBarRow(label: String, percent: Int, barColor: Color, theme: StudioTheme) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(theme.primaryText)
                .frame(width: 68, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10))
                    Capsule()
                        .fill(barColor)
                        .frame(width: max(6, geo.size.width * CGFloat(max(0, min(100, percent))) / 100.0))
                }
            }
            .frame(height: 7)

            Text("\(percent)%")
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundColor(theme.primaryText)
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
