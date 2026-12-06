import AppKit
import PulseDiskCore
import SwiftUI

private final class MainViewUIStateBox: ObservableObject {
    @Published var expandedSmartAttributeID: String? = nil
}

struct PulseDiskMainView: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    @StateObject private var uiState = MainViewUIStateBox()

    var body: some View {
        let theme = StudioTheme(isDark: viewModel.effectiveIsDark)

        ZStack {
            // Global behind-window Frosted Atelier vibrancy backdrop
            LiquidGlassBackdrop(isDark: theme.isDark)

            // 3-Zone Docked Frosted Atelier Split (Zero Floating Panels or Bottom Bars)
            HStack(spacing: 0) {
                // ZONE 1: Docked Left Rail
                PulseDiskLeftRail(viewModel: viewModel, theme: theme)

                Rectangle()
                    .fill(theme.hairline)
                    .frame(width: 1)

                // ZONE 2: Docked Center Stage
                VStack(spacing: 0) {
                    dockedTopHeaderBar(theme: theme)

                    Rectangle()
                        .fill(theme.hairline)
                        .frame(height: 1)

                    if let advisory = viewModel.runtime?.installationAdvisories.first(where: { $0.isWarning }) {
                        advisoryBanner(title: advisory.title, theme: theme)
                        Rectangle().fill(theme.hairline).frame(height: 1)
                    }

                    ScrollView(.vertical, showsIndicators: true) {
                        VStack(alignment: .leading, spacing: 14) {
                            switch viewModel.activeSection {
                            case .health:
                                summaryHealthSection(theme: theme)
                            case .speedTest:
                                speedTestBlackmagicSection(theme: theme)
                            case .details:
                                smartDetailsSection(theme: theme)
                            case .activity:
                                activitySystemSection(theme: theme)
                            }
                        }
                        .padding(18)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Rectangle()
                    .fill(theme.hairline)
                    .frame(width: 1)

                // ZONE 3: Docked Right Frosted Atelier Inspector
                // On Speed Test tab -> Shows "How Fast?" FPS Matrix + 4K & Thermal Summary!
                if viewModel.activeSection == .speedTest {
                    dockedHowFastInspector(theme: theme)
                } else {
                    dockedRightInspector(theme: theme)
                }
            }
            .ignoresSafeArea(.container, edges: .top)

            // Transient Status Toast
            if let toast = viewModel.statusToast {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(theme.signalMint)
                        Text(toast)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(theme.primaryText)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .liquidGlass(isDark: theme.isDark, cornerRadius: 999)
                    .padding(.bottom, 18)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .preferredColorScheme(viewModel.effectiveColorScheme)
        .sheet(isPresented: $viewModel.isShowingSmartctlSheet) {
            smartctlDecoderSheet(theme: theme)
        }
        .sheet(isPresented: $viewModel.isShowingSettingsSheet) {
            PulseDiskSettingsAndAboutSheet(viewModel: viewModel, theme: theme)
        }
    }

    // MARK: - Docked Top Header Bar (Zone 2)

    private func dockedTopHeaderBar(theme: StudioTheme) -> some View {
        let drive = viewModel.selectedDrive
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(viewModel.activeSection.rawValue)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    if let drive {
                        Text("\(drive.volumeName) · \(drive.model)")
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundColor(theme.secondaryText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(theme.subtleTrackFill))
                            .lineLimit(1)
                    }
                }
                Text(viewModel.activeSection.headerPrompt)
                    .font(.system(size: 11))
                    .foregroundColor(theme.secondaryText)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            // Refresh Button
            Button {
                viewModel.refreshTelemetry(recordToHistory: false, showToast: true)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Refresh")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(theme.primaryText.opacity(0.90))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.subtleTrackFill))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("Refresh Read-Only Telemetry (⌘R)")

            // 3-Icon Theme Switcher
            HStack(spacing: 2) {
                ForEach(AppThemeMode.allCases) { mode in
                    let active = viewModel.preferences.themeMode == mode
                    Button {
                        viewModel.preferences.themeMode = mode
                    } label: {
                        Image(systemName: mode.icon)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(active ? theme.primaryText : theme.secondaryText)
                            .frame(width: 25, height: 23)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(active ? theme.activeSegmentFill : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help(mode.menuTitle)
                }
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.subtleTrackFill))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // Export Dropdown Menu
            Menu {
                Button {
                    viewModel.logManualSnapshot()
                } label: {
                    Label("Log Wear Snapshot (⌘S)", systemImage: "camera.aperture")
                }
                Divider()
                Button {
                    viewModel.copyHealthCardPNGToClipboard()
                } label: {
                    Label("Copy 2x Health Card PNG (⌘C)", systemImage: "doc.on.clipboard")
                }
                Button {
                    viewModel.saveHealthCardPNGToDisk()
                } label: {
                    Label("Save 2x Health Card PNG… (⇧⌘S)", systemImage: "photo")
                }
                Divider()
                Button {
                    viewModel.copyMarkdownReportToClipboard()
                } label: {
                    Label("Copy Markdown Report (⇧⌘C)", systemImage: "doc.plaintext")
                }
                Button {
                    viewModel.exportDiagnosticReportToDisk()
                } label: {
                    Label("Export Diagnostic Report (.md)… (⌘E)", systemImage: "square.and.arrow.up")
                }
                Divider()
                Button {
                    viewModel.isShowingSmartctlSheet = true
                } label: {
                    Label("Decode smartctl Output… (⌘I)", systemImage: "doc.text.magnifyingglass")
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Export")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(theme.primaryText)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.subtleTrackFill))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .pointingHandCursor()
        }
        .padding(.horizontal, 18)
        .padding(.top, 26)
        .padding(.bottom, 12)
        .background(
            ZStack {
                VisualEffectSurface(material: .headerView, blendingMode: .withinWindow)
                theme.headerTint
            }
        )
    }

    private func advisoryBanner(title: String, theme: StudioTheme) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(theme.amberWarn)
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(theme.primaryText)
            Spacer()
            Button("Safety Guide") {
                viewModel.openSettings(tab: .forceInstallGuide)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(theme.amberWarn.opacity(theme.isDark ? 0.14 : 0.10))
    }

    // MARK: - ZONE 3: Docked Right Frosted Atelier Inspector

    private func dockedRightInspector(theme: StudioTheme) -> some View {
        let drive = viewModel.selectedDrive
        let proj = viewModel.currentProjection
        let rt = viewModel.runtime

        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Spacer().frame(height: 18)

                // Hardware Identity Block
                VStack(alignment: .leading, spacing: 8) {
                    Text("DRIVE INSPECTOR")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.6)
                        .foregroundColor(theme.sectionHeaderText)

                    if let drive {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(drive.volumeName)
                                    .font(.system(size: 13.5, weight: .bold))
                                    .foregroundColor(theme.primaryText)
                                Spacer()
                                HealthStatusPill(tier: drive.overallHealthTier, theme: theme)
                            }
                            Text(drive.model)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundColor(theme.secondaryText)

                            Divider().overlay(theme.hairline).padding(.vertical, 2)

                            inspectorRow("Device Node", value: drive.bsdName, theme: theme)
                            inspectorRow("Interconnect", value: drive.interconnect, theme: theme)
                            inspectorRow("Firmware", value: drive.firmware.isEmpty ? "Apple NVMe" : drive.firmware, theme: theme)
                            inspectorRow("Collector", value: drive.source.badgeTitle, theme: theme)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.subtleTrackFill))
                    }
                }

                // Live Telemetry Vitals
                if viewModel.selectedDrive != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("LIVE VITALS")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.6)
                            .foregroundColor(theme.sectionHeaderText)

                        VStack(spacing: 7) {
                            inspectorRow("Daily Write Pace", value: StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay), valueColor: theme.signalMint, theme: theme)
                            inspectorRow("Annual Projected", value: "\(StorageFormatter.bytes(proj.annualProjectedWriteBytes))/yr", theme: theme)
                            inspectorRow("Rated Horizon", value: proj.ratedRemainingYears.map { StorageFormatter.years($0) } ?? "N/A", valueColor: theme.signalMint, theme: theme)
                            inspectorRow("Extended Ceiling", value: StorageFormatter.years(proj.enduranceCeilingRemainingYears), theme: theme)
                            if let rt {
                                inspectorRow("Unified Swap", value: StorageFormatter.bytes(rt.swapUsedBytes), valueColor: rt.swapUsedBytes > 2_000_000_000 ? theme.amberWarn : theme.primaryText, theme: theme)
                            }
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.subtleTrackFill))
                    }
                }

                // Lifespan Calibration Controls (Always Docked & Accessible!)
                VStack(alignment: .leading, spacing: 8) {
                    Text("LIFESPAN CALIBRATION")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.6)
                        .foregroundColor(theme.sectionHeaderText)

                    VStack(alignment: .leading, spacing: 9) {
                        Toggle("Custom Age (\(Int(viewModel.preferences.customOwnedDays))d)", isOn: $viewModel.preferences.useCustomOwnedDays)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(theme.primaryText)

                        if viewModel.preferences.useCustomOwnedDays {
                            Slider(value: $viewModel.preferences.customOwnedDays, in: 30...3650, step: 30)
                                .tint(theme.signalMint)
                        }

                        Toggle("What-If (\(Int(viewModel.preferences.scenarioWriteGBPerDay)) GB/d)", isOn: $viewModel.preferences.useScenarioWriteOverride)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(theme.primaryText)

                        if viewModel.preferences.useScenarioWriteOverride {
                            Slider(value: $viewModel.preferences.scenarioWriteGBPerDay, in: 10...500, step: 10)
                                .tint(theme.systemBlueAccent)
                        }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.subtleTrackFill))
                }

                // Mac Top Bar Widget Quick Control (Disabled by Default)
                VStack(alignment: .leading, spacing: 8) {
                    Text("MAC TOP BAR WIDGET")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.6)
                        .foregroundColor(theme.sectionHeaderText)

                    VStack(alignment: .leading, spacing: 8) {
                        Toggle("Enable Top Bar Readout", isOn: $viewModel.preferences.enableTopBarWidget)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(theme.primaryText)

                        Text("Disabled by default. Shows live SSD metrics in the macOS menu bar with in-place popover tabs.")
                            .font(.system(size: 10))
                            .foregroundColor(theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)

                        Button {
                            viewModel.openSettings(tab: .generalAndWidget)
                        } label: {
                            Text("Configure Widget & About…")
                                .font(.system(size: 11, weight: .semibold))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.subtleTrackFill))
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 18)
        }
        .frame(width: 266)
        .background(
            ZStack {
                VisualEffectSurface(material: .sidebar, blendingMode: .behindWindow)
                theme.leftRailTint
            }
        )
    }

    // MARK: - ZONE 3 (Speed Test Mode): Docked Right "How Fast?" Panel

    private struct CodecFrameSizeSpec {
        let label: String
        let mbPerFrame: Double? // nil means N/A ("—")
    }

    private func dockedHowFastInspector(theme: StudioTheme) -> some View {
        let res = viewModel.lastBenchmarkResult
        let writeMBs = viewModel.isBenchmarkRunning ? viewModel.liveWriteMBps : (res?.sequentialWriteMBps ?? 0)
        let readMBs = viewModel.isBenchmarkRunning ? viewModel.liveReadMBps : (res?.sequentialReadMBps ?? 0)
        let r4kWrite = viewModel.isBenchmarkRunning ? viewModel.liveRandom4KWriteMBps : (res?.random4KWriteMBps ?? 0)
        let r4kRead = viewModel.isBenchmarkRunning ? viewModel.liveRandom4KReadMBps : (res?.random4KReadMBps ?? 0)

        let rawSpecs: [CodecFrameSizeSpec] = [
            CodecFrameSizeSpec(label: "NTSC/PAL", mbPerFrame: nil),
            CodecFrameSizeSpec(label: "1080 HD", mbPerFrame: 0.39),
            CodecFrameSizeSpec(label: "2160 4K", mbPerFrame: 4.00),
            CodecFrameSizeSpec(label: "4320 8K", mbPerFrame: 6.40),
            CodecFrameSizeSpec(label: "6480 12K", mbPerFrame: 14.30)
        ]

        let proResSpecs: [CodecFrameSizeSpec] = [
            CodecFrameSizeSpec(label: "NTSC/PAL", mbPerFrame: 0.25),
            CodecFrameSizeSpec(label: "1080 HD", mbPerFrame: 0.88),
            CodecFrameSizeSpec(label: "2160 4K", mbPerFrame: 3.51),
            CodecFrameSizeSpec(label: "4320 8K", mbPerFrame: 14.95),
            CodecFrameSizeSpec(label: "6480 12K", mbPerFrame: 33.10)
        ]

        let h265Specs: [CodecFrameSizeSpec] = [
            CodecFrameSizeSpec(label: "NTSC/PAL", mbPerFrame: 0.032),
            CodecFrameSizeSpec(label: "1080 HD", mbPerFrame: 0.088),
            CodecFrameSizeSpec(label: "2160 4K", mbPerFrame: 0.283),
            CodecFrameSizeSpec(label: "4320 8K", mbPerFrame: 1.005),
            CodecFrameSizeSpec(label: "6480 12K", mbPerFrame: nil)
        ]

        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Spacer().frame(height: 18)

                HStack {
                    Text("How Fast?")
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("MAX FPS")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.sectionHeaderText)
                }

                howFastCodecBlock(title: "RAW (5:1)", specs: rawSpecs, writeMBs: writeMBs, readMBs: readMBs, theme: theme)
                howFastCodecBlock(title: "ProRes 422 HQ", specs: proResSpecs, writeMBs: writeMBs, readMBs: readMBs, theme: theme)
                howFastCodecBlock(title: "H.265", specs: h265Specs, writeMBs: writeMBs, readMBs: readMBs, theme: theme)

                // Compact 4K Random & Thermal Vitals
                VStack(alignment: .leading, spacing: 7) {
                    Text("4K RANDOM & THERMAL")
                        .font(.system(size: 9.5, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(theme.sectionHeaderText)

                    VStack(spacing: 6) {
                        inspectorRow("4K Random Write", value: r4kWrite > 0 ? String(format: "%.1f MB/s", r4kWrite) : "—", valueColor: theme.signalMint, theme: theme)
                        inspectorRow("4K Random Read", value: r4kRead > 0 ? String(format: "%.1f MB/s", r4kRead) : "—", valueColor: theme.systemBlueAccent, theme: theme)
                        if let res, let t0 = res.startTempCelsius, let t1 = res.endTempCelsius {
                            inspectorRow("NAND Temp", value: "\(t0)°C → \(t1)°C", theme: theme)
                        }
                        inspectorRow("Target", value: viewModel.benchmarkTargetDisplayName, theme: theme)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 18)
        }
        .frame(width: 266)
        .background(
            ZStack {
                VisualEffectSurface(material: .sidebar, blendingMode: .behindWindow)
                theme.leftRailTint
            }
        )
    }

    private func howFastCodecBlock(
        title: String,
        specs: [CodecFrameSizeSpec],
        writeMBs: Double,
        readMBs: Double,
        theme: StudioTheme
    ) -> some View {
        let fpsGreen = Color(red: 0.16, green: 0.84, blue: 0.34)
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text("WRITE")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.sectionHeaderText)
                    .frame(width: 54, alignment: .trailing)
                Text("READ")
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.sectionHeaderText)
                    .frame(width: 54, alignment: .trailing)
            }

            VStack(spacing: 4) {
                ForEach(Array(specs.enumerated()), id: \.offset) { _, spec in
                    let wFps: String = {
                        guard let mb = spec.mbPerFrame, writeMBs > 0 else { return "—" }
                        return "\(max(1, Int((writeMBs / mb).rounded())))"
                    }()
                    let rFps: String = {
                        guard let mb = spec.mbPerFrame, readMBs > 0 else { return "—" }
                        return "\(max(1, Int((readMBs / mb).rounded())))"
                    }()

                    HStack(spacing: 4) {
                        Text(spec.label)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(theme.secondaryText)
                        Spacer()
                        Text(wFps)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(wFps == "—" ? theme.secondaryText.opacity(0.6) : fpsGreen)
                            .frame(width: 54, alignment: .trailing)
                        Text(rFps)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(rFps == "—" ? theme.secondaryText.opacity(0.6) : fpsGreen)
                            .frame(width: 54, alignment: .trailing)
                    }
                }
            }
            .padding(9)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
        }
    }

    private func inspectorRow(_ label: String, value: String, valueColor: Color? = nil, theme: StudioTheme) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 10.5))
                .foregroundColor(theme.secondaryText)
            Spacer(minLength: 6)
            Text(value)
                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                .foregroundColor(valueColor ?? theme.primaryText)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    // MARK: - 1. SUMMARY PAGE (Hero Card + 4-Tile Strip + Lifespan Timeline + Checks List)

    @ViewBuilder
    private func summaryHealthSection(theme: StudioTheme) -> some View {
        if let drive = viewModel.selectedDrive {
            let proj = viewModel.currentProjection
            let scoreColor = theme.tierColor(drive.overallHealthTier)

            // Hero Summary Card
            HStack(alignment: .center, spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(drive.overallHealthRating)")
                        .font(.system(size: 56, weight: .bold, design: .rounded))
                        .foregroundColor(scoreColor)
                        .monospacedDigit()
                        .lineLimit(1)
                    Text("Health score / 100")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(theme.secondaryText)
                }
                .frame(minWidth: 106, alignment: .leading)

                VStack(alignment: .leading, spacing: 7) {
                    Text(summaryHeadline(for: drive))
                        .font(.system(size: 17.5, weight: .bold))
                        .foregroundColor(theme.primaryText)

                    Text(summarySubtitle(drive: drive, proj: proj))
                        .font(.system(size: 12))
                        .foregroundColor(theme.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)

                    HeartbeatPulseWaveform(accent: scoreColor)
                        .padding(.top, 2)
                }
            }
            .padding(18)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)

            // 4-Column Metric Strip
            let wearUsed = drive.percentageUsed ?? max(0, 100 - drive.overallHealthRating)
            let tbwStr = drive.totalBytesWritten.map { StorageFormatter.bytes($0, decimals: 1) }
                ?? StorageFormatter.bytes(drive.bootBytesWritten, decimals: 1)
            let tempStr = drive.temperatureCelsius.map { "\($0) °C" } ?? "N/A"
            let freePctInt = Int(drive.freeSpacePercent.rounded())

            HStack(spacing: 10) {
                glassSummaryTile(
                    label: "Wear used",
                    value: "\(wearUsed)%",
                    sub: drive.ssdLifetimeLeftPercent.map { "\($0)% endurance left" } ?? "of rated endurance",
                    accent: scoreColor,
                    theme: theme
                )
                glassSummaryTile(
                    label: "Data written",
                    value: tbwStr,
                    sub: drive.totalBytesWritten != nil ? "Lifetime TBW" : "Since last boot",
                    accent: theme.systemBlueAccent,
                    theme: theme
                )
                glassSummaryTile(
                    label: "NAND temp",
                    value: tempStr,
                    sub: "Safe below \(viewModel.preferences.tempWarningCelsius) °C",
                    accent: (drive.temperatureCelsius ?? 0) >= viewModel.preferences.tempWarningCelsius ? theme.amberWarn : theme.signalMint,
                    theme: theme
                )
                glassSummaryTile(
                    label: "Free space",
                    value: "\(freePctInt)%",
                    sub: "\(StorageFormatter.bytes(drive.availableCapacityBytes, decimals: 1)) free",
                    accent: drive.freeSpacePercent < viewModel.preferences.freeSpaceWarningPercent ? theme.amberWarn : theme.signalMint,
                    theme: theme
                )
            }

            // Lifespan Trajectory Card
            lifespanTrajectoryCard(drive: drive, proj: proj, theme: theme)

            // Health Checks List Card
            checksListCard(drive: drive, theme: theme)
        } else {
            emptyDriveCard(theme: theme)
        }
    }

    private func summaryHeadline(for drive: DriveSnapshot) -> String {
        switch drive.overallHealthTier {
        case .ok: return "Your SSD is in excellent shape."
        case .warning: return "SSD is healthy, with minor items to watch."
        case .preFail: return "Elevated SSD wear or errors detected."
        case .failed: return "Critical SSD health alert — back up now."
        case .unknown: return "Drive detected with partial S.M.A.R.T. access."
        }
    }

    private func summarySubtitle(drive: DriveSnapshot, proj: LifespanProjection) -> String {
        let pace = StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)
        let yrs = proj.ratedRemainingYears ?? proj.industryRemainingYears
        if yrs >= 20 {
            return "No hardware faults found. At your usual \(pace), rated endurance will outlast this Mac by decades."
        }
        return "At your current \(pace), projected remaining rated lifespan is approximately \(StorageFormatter.years(yrs))."
    }

    private func glassSummaryTile(label: String, value: String, sub: String, accent: Color, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Circle().fill(accent).frame(width: 6, height: 6)
                Text(label)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(theme.secondaryText)
            }
            Text(value)
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundColor(theme.primaryText)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(sub)
                .font(.system(size: 10))
                .foregroundColor(theme.secondaryText)
                .lineLimit(1)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 13)
    }

    private func lifespanTrajectoryCard(drive: DriveSnapshot, proj: LifespanProjection, theme: StudioTheme) -> some View {
        let primaryYears = proj.ratedRemainingYears ?? proj.industryRemainingYears
        let cappedFrac = min(1.0, max(0.06, primaryYears / 20.0))
        let wearOutLabel = primaryYears >= 50 ? "50+ yrs ›" : StorageFormatter.years(primaryYears)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("How long it will last")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Text("At \(StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)) · calibrate anytime in the Right Inspector")
                        .font(.system(size: 11))
                        .foregroundColor(theme.secondaryText)
                }
                Spacer()
                Text("wear-out: \(wearOutLabel)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.signalMint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(theme.signalMint.opacity(theme.isDark ? 0.16 : 0.12)))
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Spacer().frame(width: 44)
                    Text("Typical Mac replacement (5–8 yrs)")
                        .font(.system(size: 10, weight: .medium))
                        .italic()
                        .foregroundColor(theme.secondaryText)
                    Spacer()
                }

                GeometryReader { geo in
                    let w = geo.size.width
                    ZStack(alignment: .leading) {
                        Capsule().fill(theme.subtleTrackFill).frame(height: 11)
                        Capsule()
                            .fill(LinearGradient(colors: [theme.signalMint, theme.signalMint.opacity(0.65)], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(12, w * CGFloat(cappedFrac)), height: 11)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .strokeBorder(theme.primaryText.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            .background(RoundedRectangle(cornerRadius: 4).fill(theme.primaryText.opacity(0.08)))
                            .frame(width: max(36, w * 0.16), height: 22)
                            .offset(x: w * 0.25)
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(theme.primaryText)
                            .frame(width: 2.5, height: 20)
                    }
                }
                .frame(height: 24)

                HStack {
                    Text("Today")
                    Spacer()
                    Text("5 yrs")
                    Spacer()
                    Text("10 yrs")
                    Spacer()
                    Text("15 yrs")
                    Spacer()
                    Text("20 yrs")
                }
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(theme.secondaryText)
            }

            Text(proj.plainExplanation)
                .font(.system(size: 11.5))
                .foregroundColor(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)
    }

    private func checksListCard(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let checks = buildHealthChecks(drive: drive)
        let passedCount = checks.filter(\.passed).count

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Health Checks")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text("\(passedCount) of \(checks.count) passed")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(passedCount == checks.count ? theme.signalMint : theme.amberWarn)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill((passedCount == checks.count ? theme.signalMint : theme.amberWarn).opacity(theme.isDark ? 0.16 : 0.12)))
            }

            VStack(spacing: 0) {
                ForEach(Array(checks.enumerated()), id: \.offset) { idx, item in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: item.passed ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(item.passed ? theme.signalMint : theme.amberWarn)
                            .padding(.top, 1)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(theme.primaryText)
                            Text(item.detail)
                                .font(.system(size: 11))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 8)

                    if idx < checks.count - 1 {
                        Rectangle().fill(theme.hairline).frame(height: 1)
                    }
                }
            }
        }
        .padding(16)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)
    }

    private struct HealthCheckItem {
        let title: String
        let detail: String
        let passed: Bool
    }

    private func buildHealthChecks(drive: DriveSnapshot) -> [HealthCheckItem] {
        let critOK = (drive.criticalWarningBits ?? 0) == 0
        let sparePct = drive.availableSparePercent ?? 100
        let spareOK = sparePct >= (drive.availableSpareThresholdPercent ?? 10)
        let mediaErrs = drive.mediaAndIntegrityErrors ?? 0
        let mediaOK = mediaErrs == 0
        let temp = drive.temperatureCelsius
        let tempLimit = viewModel.preferences.tempWarningCelsius
        let tempOK = (temp ?? 35) < tempLimit
        let freePct = Int(drive.freeSpacePercent.rounded())
        let freeLimit = Int(viewModel.preferences.freeSpaceWarningPercent)
        let freeOK = freePct >= freeLimit

        return [
            HealthCheckItem(
                title: critOK ? "No critical warnings" : "Critical warning flag set",
                detail: critOK ? "The NVMe controller reports zero hardware alarms." : "Controller reported warning bitmask \(drive.criticalWarningBits ?? 0).",
                passed: critOK
            ),
            HealthCheckItem(
                title: "Spare blocks at \(sparePct)%",
                detail: spareOK ? "Reserve flash for replacing worn NAND cells is healthy." : "Spare NAND blocks are approaching controller threshold.",
                passed: spareOK
            ),
            HealthCheckItem(
                title: "\(mediaErrs) media integrity errors",
                detail: mediaOK ? "No data blocks have failed an integrity check." : "Unrecovered media errors detected — back up important data.",
                passed: mediaOK
            ),
            HealthCheckItem(
                title: temp.map { "\($0) °C drive temperature" } ?? "Temperature normal",
                detail: tempOK ? "Comfortably below your \(tempLimit) °C warning level." : "Above your \(tempLimit) °C thermal threshold.",
                passed: tempOK
            ),
            HealthCheckItem(
                title: "\(freePct)% free APFS headroom",
                detail: freeOK ? "Above the \(freeLimit)% recommended for smooth wear-levelling." : "Below \(freeLimit)% — freeing space reduces write amplification.",
                passed: freeOK
            )
        ]
    }

    // MARK: - 2. SPEED TEST PAGE (Blackmagic Dual Speedometers + Center START Button + Tools + Workload Grid + Results Table)

    private func speedTestBlackmagicSection(theme: StudioTheme) -> some View {
        let res = viewModel.lastBenchmarkResult
        let writeMBs = viewModel.isBenchmarkRunning ? viewModel.liveWriteMBps : (res?.sequentialWriteMBps ?? 0)
        let readMBs = viewModel.isBenchmarkRunning ? viewModel.liveReadMBps : (res?.sequentialReadMBps ?? 0)
        let r4kWrite = viewModel.isBenchmarkRunning ? viewModel.liveRandom4KWriteMBps : (res?.random4KWriteMBps ?? 0)
        let r4kRead = viewModel.isBenchmarkRunning ? viewModel.liveRandom4KReadMBps : (res?.random4KReadMBps ?? 0)
        let maxDialScale = max(7000.0, ceil(max(writeMBs, readMBs) / 1000.0) * 1000.0)
        let ratedTBW = UInt64(max(150_000_000_000_000, (viewModel.selectedDrive?.totalCapacityBytes ?? 512_000_000_000) * 600))
        let wearText = viewModel.benchmarkStressSize.wearImpactPercentText(ratedTBWBytes: ratedTBW)

        return VStack(alignment: .leading, spacing: 14) {
            // BLACKMAGIC-STYLE DUAL SPEEDOMETER DECK WITH CENTER START/STOP TRIGGER
            VStack(spacing: 14) {
                HStack(alignment: .center, spacing: 14) {
                    // Left Speedometer: WRITE
                    DiskSpeedometerGauge(
                        title: "WRITE",
                        valueMBps: writeMBs,
                        maxScaleMBps: maxDialScale,
                        random4KMBps: r4kWrite,
                        accent: theme.signalMint,
                        isActive: viewModel.benchmarkPhase == .writingSequential || viewModel.benchmarkPhase == .random4K,
                        theme: theme
                    )

                    // Center Recessed Metallic Circular SPEED TEST START / STOP Button
                    VStack(spacing: 10) {
                        Button {
                            viewModel.chooseBenchmarkFolder()
                        } label: {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Color.white.opacity(0.78))
                                .frame(width: 28, height: 28)
                                .background(
                                    Circle()
                                        .fill(Color(red: 0.18, green: 0.19, blue: 0.22))
                                        .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                                )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("Choose Target Folder for Speed Test")

                        Button {
                            if viewModel.isBenchmarkRunning {
                                viewModel.stopSpeedBenchmark()
                            } else {
                                viewModel.startSpeedBenchmark()
                            }
                        } label: {
                            ZStack {
                                // Metallic outer ring
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: [
                                                Color(red: 0.56, green: 0.58, blue: 0.62),
                                                Color(red: 0.22, green: 0.23, blue: 0.26),
                                                Color(red: 0.44, green: 0.46, blue: 0.50)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 104, height: 104)
                                    .shadow(
                                        color: (viewModel.isBenchmarkRunning ? theme.brandAccent : Color.black).opacity(0.42),
                                        radius: 12,
                                        y: 4
                                    )

                                // Inner glossy dark / active red button core
                                Circle()
                                    .fill(
                                        RadialGradient(
                                            colors: viewModel.isBenchmarkRunning
                                                ? [Color(red: 0.90, green: 0.22, blue: 0.26), Color(red: 0.52, green: 0.10, blue: 0.14)]
                                                : [Color(red: 0.22, green: 0.24, blue: 0.27), Color(red: 0.06, green: 0.065, blue: 0.08)],
                                            center: .top,
                                            startRadius: 6,
                                            endRadius: 56
                                        )
                                    )
                                    .frame(width: 92, height: 92)
                                    .overlay(
                                        Circle()
                                            .strokeBorder(
                                                viewModel.isBenchmarkRunning ? theme.brandAccent : Color(red: 0.04, green: 0.74, blue: 1.00).opacity(0.55),
                                                lineWidth: 1.5
                                            )
                                    )

                                VStack(spacing: 2) {
                                    if viewModel.isBenchmarkRunning {
                                        ProgressView()
                                            .controlSize(.mini)
                                            .tint(.white)
                                        Text("STOP")
                                            .font(.system(size: 14, weight: .heavy))
                                            .tracking(1.0)
                                            .foregroundColor(.white)
                                    } else {
                                        Text("SPEED TEST")
                                            .font(.system(size: 8.5, weight: .bold))
                                            .tracking(0.8)
                                            .foregroundColor(Color.white.opacity(0.75))
                                        Text("START")
                                            .font(.system(size: 15, weight: .heavy))
                                            .tracking(1.0)
                                            .foregroundColor(.white)
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()

                        Text(viewModel.isBenchmarkRunning ? "\(viewModel.benchmarkPhase.rawValue) · \(Int(viewModel.benchmarkProgress * 100))%" : "F_NOCACHE")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(viewModel.isBenchmarkRunning ? theme.signalMint : theme.secondaryText)
                            .lineLimit(1)
                    }
                    .frame(width: 118)

                    // Right Speedometer: READ
                    DiskSpeedometerGauge(
                        title: "READ",
                        valueMBps: readMBs,
                        maxScaleMBps: maxDialScale,
                        random4KMBps: r4kRead,
                        accent: theme.systemBlueAccent,
                        isActive: viewModel.benchmarkPhase == .readingSequential || viewModel.benchmarkPhase == .random4K,
                        theme: theme
                    )
                }

                if viewModel.isBenchmarkRunning {
                    ProgressView(value: viewModel.benchmarkProgress)
                        .tint(theme.signalMint)
                }

                Divider().overlay(theme.hairline)

                // BENCHMARK TOOLS & CONFIGURATION BAR
                HStack(alignment: .top, spacing: 12) {
                    // Stress File Size
                    VStack(alignment: .leading, spacing: 5) {
                        Text("STRESS SIZE")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.5)
                            .foregroundColor(theme.sectionHeaderText)

                        HStack(spacing: 3) {
                            ForEach(BenchmarkStressSize.allCases) { sz in
                                let active = viewModel.benchmarkStressSize == sz
                                let shortLabel = sz == .quick256MB ? "256 MB" : (sz == .standard1GB ? "1 GB" : "4 GB")
                                Button {
                                    viewModel.benchmarkStressSize = sz
                                } label: {
                                    Text(shortLabel)
                                        .font(.system(size: 11, weight: active ? .bold : .medium, design: .monospaced))
                                        .foregroundColor(active ? theme.primaryText : theme.secondaryText)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 5)
                                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(active ? theme.activeSegmentFill : Color.clear))
                                }
                                .buttonStyle(.plain)
                                .disabled(viewModel.isBenchmarkRunning)
                                .pointingHandCursor()
                            }
                        }
                        .padding(2.5)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(theme.subtleTrackFill))
                    }

                    // Target Volume / Folder
                    VStack(alignment: .leading, spacing: 5) {
                        Text("TARGET VOLUME / FOLDER")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.5)
                            .foregroundColor(theme.sectionHeaderText)

                        HStack(spacing: 6) {
                            Image(systemName: "folder.fill")
                                .font(.system(size: 10.5))
                                .foregroundColor(theme.systemBlueAccent)
                            Text(viewModel.benchmarkTargetURL?.path ?? viewModel.benchmarkTargetDisplayName)
                                .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                                .foregroundColor(theme.primaryText)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .frame(maxWidth: 165, alignment: .leading)

                            Button("Choose…") {
                                viewModel.chooseBenchmarkFolder()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(viewModel.isBenchmarkRunning)

                            if viewModel.benchmarkTargetURL != nil {
                                Button("Reset") {
                                    viewModel.benchmarkTargetURL = nil
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isBenchmarkRunning)
                            }
                        }
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(theme.subtleTrackFill))
                    }

                    Spacer(minLength: 4)

                    // Wear & Auto-Cleanup Safety
                    VStack(alignment: .leading, spacing: 4) {
                        Text("WEAR & SAFETY")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.5)
                            .foregroundColor(theme.sectionHeaderText)
                        Text("\(wearText) · Temp file auto-deleted.")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(theme.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: 180, alignment: .leading)
                }

                if let err = viewModel.benchmarkErrorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(theme.brandAccent)
                        Text(err)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(theme.brandAccent)
                    }
                }
            }
            .padding(16)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)

            // "Will It Work?" CODEC & FORMAT CHECKMARK MATRIX (Reference Layout)
            willItWorkMatrixCard(writeMBs: writeMBs, readMBs: readMBs, hasResult: res != nil || viewModel.isBenchmarkRunning, theme: theme)

            // MULTI-RUN TEST RESULTS TABLE
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Test Results Table")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        Text("Recorded uncached benchmark runs with throughput and NAND temperature delta.")
                            .font(.system(size: 10.5))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    if !viewModel.benchmarkHistory.isEmpty {
                        Button("Clear Table") {
                            viewModel.clearBenchmarkHistory()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                HStack(spacing: 6) {
                    Text("TIME").frame(width: 62, alignment: .leading)
                    Text("DRIVE").frame(maxWidth: .infinity, alignment: .leading)
                    Text("SIZE").frame(width: 50, alignment: .trailing)
                    Text("WRITE").frame(width: 78, alignment: .trailing)
                    Text("READ").frame(width: 78, alignment: .trailing)
                    Text("4K W").frame(width: 66, alignment: .trailing)
                    Text("4K R").frame(width: 66, alignment: .trailing)
                    Text("TEMP Δ").frame(width: 56, alignment: .trailing)
                }
                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                .foregroundColor(theme.sectionHeaderText)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.subtleTrackFill))

                if viewModel.benchmarkHistory.isEmpty {
                    Text("No test results yet — press START between the speedometers above to record your first run.")
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 16)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(viewModel.benchmarkHistory.enumerated()), id: \.element.id) { idx, run in
                            let sizeLabel = run.stressSizeMB >= 1024 ? "\(run.stressSizeMB / 1024) GB" : "\(run.stressSizeMB) MB"
                            HStack(spacing: 6) {
                                Text(Self.timeFormatter.string(from: run.timestamp))
                                    .frame(width: 62, alignment: .leading)
                                    .foregroundColor(theme.secondaryText)
                                Text(run.targetVolumeName)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .foregroundColor(theme.primaryText)
                                    .lineLimit(1)
                                Text(sizeLabel)
                                    .frame(width: 50, alignment: .trailing)
                                    .foregroundColor(theme.secondaryText)
                                Text(String(format: "%.0f MB/s", run.sequentialWriteMBps))
                                    .frame(width: 78, alignment: .trailing)
                                    .foregroundColor(theme.signalMint)
                                    .fontWeight(.bold)
                                Text(String(format: "%.0f MB/s", run.sequentialReadMBps))
                                    .frame(width: 78, alignment: .trailing)
                                    .foregroundColor(theme.systemBlueAccent)
                                    .fontWeight(.bold)
                                Text(String(format: "%.1f", run.random4KWriteMBps))
                                    .frame(width: 66, alignment: .trailing)
                                    .foregroundColor(theme.primaryText)
                                Text(String(format: "%.1f", run.random4KReadMBps))
                                    .frame(width: 66, alignment: .trailing)
                                    .foregroundColor(theme.primaryText)
                                Text(tempDeltaText(run))
                                    .frame(width: 56, alignment: .trailing)
                                    .foregroundColor(theme.secondaryText)
                            }
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 7)

                            if idx < viewModel.benchmarkHistory.count - 1 {
                                Rectangle().fill(theme.hairline).frame(height: 1)
                            }
                        }
                    }
                }
            }
            .padding(16)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)
        }
    }

    private struct VideoFormatRequirement {
        let format: String
        let rawMBps: Double?
        let proResMBps: Double?
        let h265MBps: Double?
    }

    private func willItWorkMatrixCard(writeMBs: Double, readMBs: Double, hasResult: Bool, theme: StudioTheme) -> some View {
        let rows: [VideoFormatRequirement] = [
            VideoFormatRequirement(format: "NTSC/PAL",   rawMBps: nil,  proResMBps: 7.5,   h265MBps: 1.0),
            VideoFormatRequirement(format: "720p60",     rawMBps: nil,  proResMBps: 14.0,  h265MBps: 2.5),
            VideoFormatRequirement(format: "1080i60",    rawMBps: nil,  proResMBps: 27.5,  h265MBps: 4.5),
            VideoFormatRequirement(format: "1080p25",    rawMBps: 20.0, proResMBps: 23.0,  h265MBps: 3.0),
            VideoFormatRequirement(format: "1080p60",    rawMBps: 48.0, proResMBps: 55.0,  h265MBps: 6.5),
            VideoFormatRequirement(format: "2K DCI 24",  rawMBps: 25.0, proResMBps: 26.0,  h265MBps: 4.0),
            VideoFormatRequirement(format: "2160p25",    rawMBps: 100,  proResMBps: 88.0,  h265MBps: 8.0),
            VideoFormatRequirement(format: "2160p60",    rawMBps: 240,  proResMBps: 212.0, h265MBps: 18.0),
            VideoFormatRequirement(format: "4320p25",    rawMBps: 160,  proResMBps: 374.0, h265MBps: 26.0),
            VideoFormatRequirement(format: "4320p60",    rawMBps: 384,  proResMBps: 896.0, h265MBps: 62.0),
            VideoFormatRequirement(format: "8K DCI 24",  rawMBps: 155,  proResMBps: 360.0, h265MBps: 25.0),
            VideoFormatRequirement(format: "8K DCI 60",  rawMBps: 388,  proResMBps: 900.0, h265MBps: 64.0),
            VideoFormatRequirement(format: "12K DCI 24", rawMBps: 345,  proResMBps: 795.0, h265MBps: nil),
            VideoFormatRequirement(format: "12K DCI 60", rawMBps: 860,  proResMBps: 1985.0, h265MBps: nil)
        ]

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Will It Work?")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text("See \"How Fast?\" max FPS in the Right Panel →")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(theme.secondaryText)
            }

            // Codec Group Headers
            HStack(spacing: 4) {
                Text("")
                    .frame(width: 82, alignment: .leading)
                Text("RAW (5:1)")
                    .frame(maxWidth: .infinity)
                Text("ProRes 422 HQ")
                    .frame(maxWidth: .infinity)
                Text("H.265")
                    .frame(maxWidth: .infinity)
            }
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(theme.primaryText)
            .padding(.horizontal, 8)
            .padding(.top, 2)

            // Sub-Headers (FORMAT | WRITE READ | WRITE READ | WRITE READ)
            HStack(spacing: 4) {
                Text("FORMAT")
                    .frame(width: 82, alignment: .leading)
                Group {
                    Text("WRITE").frame(maxWidth: .infinity)
                    Text("READ").frame(maxWidth: .infinity)
                }
                Group {
                    Text("WRITE").frame(maxWidth: .infinity)
                    Text("READ").frame(maxWidth: .infinity)
                }
                Group {
                    Text("WRITE").frame(maxWidth: .infinity)
                    Text("READ").frame(maxWidth: .infinity)
                }
            }
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .foregroundColor(theme.sectionHeaderText)
            .padding(.horizontal, 8)
            .padding(.bottom, 2)

            // 14 Format Rows with Crisp Alternating Bands & Green Checkmarks
            VStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.offset) { idx, row in
                    HStack(spacing: 4) {
                        Text(row.format)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(theme.primaryText.opacity(0.88))
                            .frame(width: 82, alignment: .leading)

                        codecCheckCell(req: row.rawMBps, measured: writeMBs, hasResult: hasResult, theme: theme)
                        codecCheckCell(req: row.rawMBps, measured: readMBs, hasResult: hasResult, theme: theme)
                        codecCheckCell(req: row.proResMBps, measured: writeMBs, hasResult: hasResult, theme: theme)
                        codecCheckCell(req: row.proResMBps, measured: readMBs, hasResult: hasResult, theme: theme)
                        codecCheckCell(req: row.h265MBps, measured: writeMBs, hasResult: hasResult, theme: theme)
                        codecCheckCell(req: row.h265MBps, measured: readMBs, hasResult: hasResult, theme: theme)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4.5)
                    .background(
                        idx % 2 == 0
                            ? (theme.isDark ? Color.white.opacity(0.035) : Color.black.opacity(0.03))
                            : Color.clear
                    )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(theme.hairline, lineWidth: 1))
        }
        .padding(16)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)
    }

    @ViewBuilder
    private func codecCheckCell(req: Double?, measured: Double, hasResult: Bool, theme: StudioTheme) -> some View {
        let checkGreen = Color(red: 0.16, green: 0.84, blue: 0.34)
        if let req {
            if !hasResult || measured <= 0 {
                Text("—")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(theme.secondaryText.opacity(0.45))
                    .frame(maxWidth: .infinity)
            } else if measured >= req {
                Image(systemName: "checkmark")
                    .font(.system(size: 10.5, weight: .heavy))
                    .foregroundColor(checkGreen)
                    .frame(maxWidth: .infinity)
            } else {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(theme.brandAccent.opacity(0.85))
                    .frame(maxWidth: .infinity)
            }
        } else {
            Text("—")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(theme.secondaryText.opacity(0.45))
                .frame(maxWidth: .infinity)
        }
    }

    private func tempDeltaText(_ run: DiskSpeedBenchmarkResult) -> String {
        guard let t0 = run.startTempCelsius, let t1 = run.endTempCelsius else { return "—" }
        let d = t1 - t0
        return d >= 0 ? "+\(d)°C" : "\(d)°C"
    }

    // MARK: - 3. S.M.A.R.T. & SNAPSHOTS PAGE

    @ViewBuilder
    private func smartDetailsSection(theme: StudioTheme) -> some View {
        if let drive = viewModel.selectedDrive {
            HStack(spacing: 8) {
                Button {
                    viewModel.logManualSnapshot()
                } label: {
                    Label("Log Snapshot", systemImage: "camera.aperture")
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.signalMint)

                Button {
                    viewModel.isShowingSmartctlSheet = true
                } label: {
                    Label("Decode smartctl…", systemImage: "doc.text.magnifyingglass")
                }
                .buttonStyle(.bordered)

                Button {
                    viewModel.copyHealthCardPNGToClipboard()
                } label: {
                    Label("Copy 2x PNG", systemImage: "photo")
                }
                .buttonStyle(.bordered)

                Button {
                    viewModel.exportDiagnosticReportToDisk()
                } label: {
                    Label("Export .md", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.bordered)

                Spacer()
            }
            .padding(12)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 13)

            // Full S.M.A.R.T. Register List
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("S.M.A.R.T. Attributes List")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        Text("Click any row to expand its plain-English hardware explanation.")
                            .font(.system(size: 11))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    Text("\(drive.indicators.count) attributes")
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }

                VStack(spacing: 0) {
                    ForEach(Array(drive.indicators.enumerated()), id: \.element.id) { idx, attr in
                        let expanded = uiState.expandedSmartAttributeID == attr.id
                        VStack(alignment: .leading, spacing: 6) {
                            Button {
                                withAnimation(.easeInOut(duration: 0.16)) {
                                    uiState.expandedSmartAttributeID = expanded ? nil : attr.id
                                }
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: expanded ? "chevron.down" : "chevron.right")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundColor(theme.secondaryText)
                                        .frame(width: 12)

                                    Text(attr.name)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(theme.primaryText)

                                    Spacer()

                                    Text(attr.formattedValue)
                                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(theme.primaryText)

                                    HealthStatusPill(tier: attr.status, theme: theme)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()

                            if expanded {
                                Text(attr.plainExplanation)
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.secondaryText)
                                    .padding(.leading, 22)
                                    .padding(.bottom, 4)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, 8)

                        if idx < drive.indicators.count - 1 {
                            Rectangle().fill(theme.hairline).frame(height: 1)
                        }
                    }
                }
            }
            .padding(16)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)

            // Saved Wear Snapshots
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Saved Wear Snapshots")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("\(viewModel.historyForSelectedDrive.count) recorded")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }

                VStack(spacing: 0) {
                    ForEach(Array(viewModel.historyForSelectedDrive.reversed().enumerated()), id: \.element.id) { idx, snap in
                        HStack(spacing: 12) {
                            Text(Self.dateTimeFormatter.string(from: snap.capturedAt))
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(theme.secondaryText)
                            Spacer()
                            Text("Health \(snap.overallHealthRating)%")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundColor(theme.signalMint)
                            if let tbw = snap.totalBytesWritten {
                                Text(StorageFormatter.bytes(tbw))
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundColor(theme.primaryText)
                            }
                            if let temp = snap.temperatureCelsius {
                                Text("\(temp) °C")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(theme.secondaryText)
                            }
                        }
                        .padding(.vertical, 7)

                        if idx < viewModel.historyForSelectedDrive.count - 1 {
                            Rectangle().fill(theme.hairline).frame(height: 1)
                        }
                    }
                }
            }
            .padding(16)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)
        } else {
            emptyDriveCard(theme: theme)
        }
    }

    // MARK: - 4. ACTIVITY & SYSTEM PAGE

    private func activitySystemSection(theme: StudioTheme) -> some View {
        let rt = viewModel.runtime
        let writers = viewModel.topWriters
        let maxBytes = max(1, writers.map(\.bytesWritten).max() ?? 1)

        return VStack(alignment: .leading, spacing: 14) {
            if let rt {
                HStack(spacing: 10) {
                    glassSummaryTile(
                        label: "Apple Silicon",
                        value: rt.chipBrand,
                        sub: "\(rt.cpuCoreCount) cores · arm64",
                        accent: theme.signalMint,
                        theme: theme
                    )
                    glassSummaryTile(
                        label: "Unified RAM",
                        value: StorageFormatter.bytes(rt.physicalRAMBytes, decimals: 0),
                        sub: "macOS \(rt.macOSVersion.isEmpty ? "13.0+" : rt.macOSVersion)",
                        accent: theme.systemBlueAccent,
                        theme: theme
                    )
                    glassSummaryTile(
                        label: "Swap Used",
                        value: StorageFormatter.bytes(rt.swapUsedBytes),
                        sub: rt.swapUsedBytes > 2_000_000_000 ? "High swap pressure" : "Healthy low swap",
                        accent: rt.swapUsedBytes > 2_000_000_000 ? theme.amberWarn : theme.signalMint,
                        theme: theme
                    )
                    glassSummaryTile(
                        label: "Uptime",
                        value: rt.formattedUptime,
                        sub: rt.isEmbeddedSmartctl ? "smartctl 7.5 built-in" : "IOKit Native",
                        accent: theme.signalMint,
                        theme: theme
                    )
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Top App Disk Writers (Since Launch)")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        Text("Live read-only Darwin `libproc` inspection showing which running apps write the most to your SSD.")
                            .font(.system(size: 11))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    Text("\(writers.count) active")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }

                if writers.isEmpty {
                    Text("No process write telemetry reported yet. Click Refresh to sample running processes.")
                        .font(.system(size: 12))
                        .foregroundColor(theme.secondaryText)
                        .padding(.vertical, 12)
                } else {
                    VStack(spacing: 9) {
                        ForEach(writers.prefix(12)) { proc in
                            let frac = Double(proc.bytesWritten) / Double(maxBytes)
                            VStack(spacing: 4) {
                                HStack {
                                    Text(proc.processName)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(theme.primaryText)
                                    Text("PID \(proc.pid)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(theme.secondaryText)
                                    Spacer()
                                    Text(StorageFormatter.bytes(proc.bytesWritten))
                                        .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                        .foregroundColor(theme.signalMint)
                                }
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(theme.subtleTrackFill)
                                        Capsule()
                                            .fill(theme.signalMint.opacity(0.85))
                                            .frame(width: max(6, geo.size.width * CGFloat(frac)))
                                    }
                                }
                                .frame(height: 6)
                            }
                        }
                    }
                }
            }
            .padding(16)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)
        }
    }

    private func emptyDriveCard(theme: StudioTheme) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "internaldrive")
                .font(.system(size: 28))
                .foregroundColor(theme.secondaryText)
            Text("Loading SSD Telemetry…")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(theme.primaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(40)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 15)
    }

    // MARK: - Decode smartctl Sheet

    private func smartctlDecoderSheet(theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Decode Pasted `smartctl` Report")
                        .font(.system(size: 15, weight: .bold))
                    Text("Paste plain-text or JSON output from `smartctl -a disk0` to inspect any Mac's SSD safely offline.")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                }
                Spacer()
                Button("Close") {
                    viewModel.isShowingSmartctlSheet = false
                }
            }

            TextEditor(text: $viewModel.pastedSmartctlText)
                .font(.system(size: 11.5, design: .monospaced))
                .frame(minHeight: 240)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.25), lineWidth: 1))

            HStack {
                Button("Load Sample NVMe Report") {
                    viewModel.loadSampleSmartctlIntoSheet()
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("Decode Report") {
                    viewModel.decodePastedSmartctlReport()
                }
                .buttonStyle(.borderedProminent)
                .tint(theme.signalMint)
            }
        }
        .padding(20)
        .frame(width: 620, height: 400)
        .background(LiquidGlassBackdrop(isDark: theme.isDark))
    }

    // MARK: - Formatters

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        return df
    }()

    private static let dateTimeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm"
        return df
    }()
}
