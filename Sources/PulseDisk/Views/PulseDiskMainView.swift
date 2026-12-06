import AppKit
import PulseDiskCore
import SwiftUI

private final class MainViewUIStateBox: ObservableObject {
    @Published var expandedSmartAttributeID: String? = nil
    @Published var isRightInspectorVisible: Bool = true
}

struct PulseDiskMainView: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    @StateObject private var uiState = MainViewUIStateBox()

    var body: some View {
        let theme = StudioTheme(isDark: viewModel.effectiveIsDark)

        ZStack {
            // Subtle Frosted Atelier backdrop
            ZStack {
                VisualEffectSurface(material: .underWindowBackground, blendingMode: .behindWindow)
                theme.stageBase
            }
            .ignoresSafeArea()

            // 3-Zone Docked Layout (Image 2 Shell + Image 1 Clean Content)
            HStack(spacing: 0) {
                // ZONE 1: Left Sidebar
                PulseDiskLeftRail(viewModel: viewModel, theme: theme)

                Rectangle()
                    .fill(theme.hairline)
                    .frame(width: 1)

                // ZONE 2 + ZONE 3 under one crisp unified top header bar (Matches Image 2!)
                VStack(spacing: 0) {
                    dockedTopHeaderBar(theme: theme)

                    Rectangle()
                        .fill(theme.hairline)
                        .frame(height: 1)

                    if let advisory = viewModel.runtime?.installationAdvisories.first(where: { $0.isWarning }) {
                        advisoryBanner(title: advisory.title, theme: theme)
                        Rectangle().fill(theme.hairline).frame(height: 1)
                    }

                    HStack(spacing: 0) {
                        // ZONE 2: Center Scrollable Stage
                        ScrollView(.vertical, showsIndicators: true) {
                            VStack(alignment: .leading, spacing: 18) {
                                switch viewModel.activeSection {
                                case .health:
                                    cleanHealthSection(theme: theme)
                                case .speedTest:
                                    speedTestSection(theme: theme)
                                case .details:
                                    smartDetailsSection(theme: theme)
                                case .activity:
                                    activitySystemSection(theme: theme)
                                }
                            }
                            .padding(.horizontal, 24)
                            .padding(.vertical, 20)
                            .frame(maxWidth: 720)
                            .frame(maxWidth: .infinity)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        // ZONE 3: Collapsible Right Sidebar
                        if uiState.isRightInspectorVisible {
                            Rectangle()
                                .fill(theme.hairline)
                                .frame(width: 1)

                            if viewModel.activeSection == .speedTest {
                                dockedHowFastInspector(theme: theme)
                            } else {
                                dockedRightInspector(theme: theme)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .ignoresSafeArea(.container, edges: .top)

            // Transient Status Toast (Outline Icon)
            if let toast = viewModel.statusToast {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(theme.emeraldOk)
                        Text(toast)
                            .font(.system(size: 12.5, weight: .medium))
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

    // MARK: - Unified Top Header Bar (Image 2: Outline-Only Icons + Right Sidebar Toggle)

    private func dockedTopHeaderBar(theme: StudioTheme) -> some View {
        let drive = viewModel.selectedDrive
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.activeSection.rawValue)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(theme.primaryText)
                Text(
                    drive.map { "\(viewModel.activeSection.headerPrompt) · \($0.model)" }
                        ?? viewModel.activeSection.headerPrompt
                )
                .font(.system(size: 11.5, weight: .regular))
                .foregroundColor(theme.secondaryText)
                .lineLimit(1)
            }

            Spacer(minLength: 8)

            // Outline Refresh Icon
            Button {
                viewModel.refreshTelemetry(recordToHistory: false, showToast: true)
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundColor(theme.primaryText.opacity(0.82))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("Refresh Read-Only Telemetry (⌘R)")

            // Outline Theme Cycle Icon
            Button {
                let all = AppThemeMode.allCases
                if let idx = all.firstIndex(of: viewModel.preferences.themeMode) {
                    viewModel.preferences.themeMode = all[(idx + 1) % all.count]
                }
            } label: {
                Image(systemName: viewModel.preferences.themeMode.icon)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundColor(theme.primaryText.opacity(0.82))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("Theme: \(viewModel.preferences.themeMode.menuTitle)")

            // Outline Export Menu
            Menu {
                Button {
                    viewModel.logManualSnapshot()
                } label: {
                    Label("Log Wear Snapshot (⌘S)", systemImage: "camera")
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
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundColor(theme.primaryText.opacity(0.82))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .pointingHandCursor()
            .help("Export & Diagnostics")

            // Outline Right Sidebar Toggle (Matches Image 2!)
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    uiState.isRightInspectorVisible.toggle()
                }
            } label: {
                Image(systemName: "sidebar.right")
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundColor(uiState.isRightInspectorVisible ? theme.signalMint : theme.primaryText.opacity(0.75))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help(uiState.isRightInspectorVisible ? "Hide Right Inspector" : "Show Right Inspector")
        }
        .padding(.horizontal, 18)
        .padding(.top, 22)
        .padding(.bottom, 10)
        .background(
            ZStack {
                VisualEffectSurface(material: .headerView, blendingMode: .withinWindow)
                theme.headerTint
            }
        )
    }

    private func advisoryBanner(title: String, theme: StudioTheme) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 13))
                .foregroundColor(theme.amberWarn)
            Text(title)
                .font(.system(size: 12, weight: .medium))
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
        .background(theme.amberWarn.opacity(theme.isDark ? 0.12 : 0.08))
    }

    // MARK: - ZONE 3: Docked Right Sidebar (Image 2 Clean Grouped Cards — Zero Serial)

    private func dockedRightInspector(theme: StudioTheme) -> some View {
        let drive = viewModel.selectedDrive

        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                // Drive Card
                if let drive {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Drive")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(theme.primaryText)

                        VStack(spacing: 0) {
                            inspectorRow("Model", value: drive.model, theme: theme)
                            Divider().overlay(theme.hairline)
                            inspectorRow("Device", value: drive.bsdName, theme: theme)
                            Divider().overlay(theme.hairline)
                            inspectorRow("Connection", value: drive.interconnect, theme: theme)
                            Divider().overlay(theme.hairline)
                            inspectorRow("Firmware", value: drive.firmware.isEmpty ? "Apple NVMe" : drive.firmware, theme: theme)
                            Divider().overlay(theme.hairline)
                            inspectorRow("Data source", value: drive.source.badgeTitle, theme: theme)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 11)
                    }
                }

                // What-if Card
                VStack(alignment: .leading, spacing: 8) {
                    Text("What-if")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)

                    VStack(alignment: .leading, spacing: 0) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .center) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Custom Mac age")
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundColor(theme.primaryText)
                                    Text("Use \(Int(viewModel.preferences.customOwnedDays)) days instead of estimated")
                                        .font(.system(size: 11))
                                        .foregroundColor(theme.secondaryText)
                                }
                                Spacer(minLength: 8)
                                LiquidGlassToggle(isOn: $viewModel.preferences.useCustomOwnedDays, theme: theme)
                            }
                            if viewModel.preferences.useCustomOwnedDays {
                                Slider(value: $viewModel.preferences.customOwnedDays, in: 30...3650, step: 30)
                                    .tint(theme.signalMint)
                            }
                        }
                        .padding(.vertical, 10)

                        Divider().overlay(theme.hairline)

                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .center) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Daily writes")
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundColor(theme.primaryText)
                                    Text("Pretend \(Int(viewModel.preferences.scenarioWriteGBPerDay)) GB a day")
                                        .font(.system(size: 11))
                                        .foregroundColor(theme.secondaryText)
                                }
                                Spacer(minLength: 8)
                                LiquidGlassToggle(isOn: $viewModel.preferences.useScenarioWriteOverride, theme: theme)
                            }
                            if viewModel.preferences.useScenarioWriteOverride {
                                Slider(value: $viewModel.preferences.scenarioWriteGBPerDay, in: 10...500, step: 10)
                                    .tint(theme.signalMint)
                            }
                        }
                        .padding(.vertical, 10)
                    }
                    .padding(.horizontal, 12)
                    .liquidGlassCard(isDark: theme.isDark, cornerRadius: 11)
                }

                // Menu bar Card (Upgraded with Live Preview + Quick Style Selector + Liquid Glass Toggle)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Menu bar")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)

                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .center, spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Show in menu bar")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(theme.primaryText)
                                Text("Live SSD status at a glance")
                                    .font(.system(size: 11))
                                    .foregroundColor(theme.secondaryText)
                            }
                            Spacer(minLength: 6)
                            LiquidGlassToggle(isOn: $viewModel.preferences.enableTopBarWidget, theme: theme)
                        }
                        .padding(.vertical, 10)

                        Divider().overlay(theme.hairline)

                        // Compact Live Preview & Metric Style Selector
                        let cols = TopBarStatusRenderer.columns(
                            style: viewModel.preferences.menuBarMetric,
                            drive: viewModel.primaryHardwareDrive,
                            projection: viewModel.primaryHardwareProjection
                        )
                        HStack(spacing: 8) {
                            Text("Preview")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                            Spacer()
                            HStack(spacing: 7) {
                                if cols.isEmpty {
                                    Image(systemName: "internaldrive")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundColor(theme.primaryText)
                                } else {
                                    ForEach(Array(cols.enumerated()), id: \.offset) { _, col in
                                        VStack(alignment: .leading, spacing: -1) {
                                            Text(col.topLabel)
                                                .font(.system(size: 7.5, weight: .semibold))
                                                .foregroundColor(theme.secondaryText)
                                            Text(col.bottomValue)
                                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                                .foregroundColor(theme.primaryText)
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .liquidGlass(isDark: theme.isDark, cornerRadius: 8)
                            .opacity(viewModel.preferences.enableTopBarWidget ? 1.0 : 0.55)
                        }
                        .padding(.vertical, 9)

                        if viewModel.preferences.enableTopBarWidget {
                            Divider().overlay(theme.hairline)

                            HStack {
                                Text("Style")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(theme.secondaryText)
                                Spacer()
                                Picker("", selection: $viewModel.preferences.menuBarMetric) {
                                    ForEach(MenuBarMetricStyle.allCases) { style in
                                        Text(style.rawValue).tag(style)
                                    }
                                }
                                .labelsHidden()
                                .pickerStyle(.menu)
                                .controlSize(.small)
                            }
                            .padding(.vertical, 8)
                        }
                    }
                    .padding(.horizontal, 12)
                    .liquidGlassCard(isDark: theme.isDark, cornerRadius: 11)
                }
            }
            .padding(16)
        }
        .frame(width: 262)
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
        let mbPerFrame: Double?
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
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("How Fast?")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("Max FPS")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(theme.secondaryText)
                }

                howFastCodecBlock(title: "RAW (5:1)", specs: rawSpecs, writeMBs: writeMBs, readMBs: readMBs, theme: theme)
                howFastCodecBlock(title: "ProRes 422 HQ", specs: proResSpecs, writeMBs: writeMBs, readMBs: readMBs, theme: theme)
                howFastCodecBlock(title: "H.265", specs: h265Specs, writeMBs: writeMBs, readMBs: readMBs, theme: theme)

                VStack(alignment: .leading, spacing: 8) {
                    Text("4K Random & Thermal")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)

                    VStack(spacing: 0) {
                        inspectorRow("4K Write", value: r4kWrite > 0 ? String(format: "%.1f MB/s", r4kWrite) : "—", valueColor: theme.signalMint, theme: theme)
                        Divider().overlay(theme.hairline)
                        inspectorRow("4K Read", value: r4kRead > 0 ? String(format: "%.1f MB/s", r4kRead) : "—", valueColor: theme.systemBlueAccent, theme: theme)
                        if let res, let t0 = res.startTempCelsius, let t1 = res.endTempCelsius {
                            Divider().overlay(theme.hairline)
                            inspectorRow("NAND temp", value: "\(t0)°C → \(t1)°C", theme: theme)
                        }
                        Divider().overlay(theme.hairline)
                        inspectorRow("Target", value: viewModel.benchmarkTargetDisplayName, theme: theme)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .liquidGlassCard(isDark: theme.isDark, cornerRadius: 11)
                }
            }
            .padding(16)
        }
        .frame(width: 262)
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
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text("Write")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(theme.secondaryText)
                    .frame(width: 52, alignment: .trailing)
                Text("Read")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(theme.secondaryText)
                    .frame(width: 52, alignment: .trailing)
            }

            VStack(spacing: 0) {
                ForEach(Array(specs.enumerated()), id: \.offset) { idx, spec in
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
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundColor(theme.secondaryText)
                        Spacer()
                        Text(wFps)
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(wFps == "—" ? theme.secondaryText.opacity(0.55) : theme.emeraldOk)
                            .frame(width: 52, alignment: .trailing)
                        Text(rFps)
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(rFps == "—" ? theme.secondaryText.opacity(0.55) : theme.emeraldOk)
                            .frame(width: 52, alignment: .trailing)
                    }
                    .padding(.vertical, 6)

                    if idx < specs.count - 1 {
                        Divider().overlay(theme.hairline)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 2)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 11)
        }
    }

    private func inspectorRow(_ label: String, value: String, valueColor: Color? = nil, theme: StudioTheme) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12, weight: .regular))
                .foregroundColor(theme.secondaryText)
            Spacer(minLength: 6)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .foregroundColor(valueColor ?? theme.primaryText)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.vertical, 8)
    }

    // MARK: - 1. HEALTH PAGE (Matches Image 1 Clean Apple Settings Grouped List Style!)

    @ViewBuilder
    private func cleanHealthSection(theme: StudioTheme) -> some View {
        if let drive = viewModel.selectedDrive {
            let proj = viewModel.currentProjection
            let tierColor = theme.tierColor(drive.overallHealthTier)
            let wearUsed = drive.percentageUsed ?? max(0, 100 - drive.overallHealthRating)
            let tbwStr = drive.totalBytesWritten.map { StorageFormatter.bytes($0, decimals: 1) }
                ?? StorageFormatter.bytes(drive.bootBytesWritten, decimals: 1)
            let tempStr = drive.temperatureCelsius.map { "\($0) °C" } ?? "N/A"
            let freePct = max(0.0, min(100.0, drive.freeSpacePercent))
            let freePctInt = Int(freePct.rounded())
            let paceStr = StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)

            // Centered Hero Header (Matches Image 1!)
            VStack(spacing: 10) {
                PulseDiskLogoMark(size: 54)

                Text(healthHeroTitle(for: drive))
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(theme.primaryText)

                Text(healthHeroSubtitle(drive: drive, proj: proj))
                    .font(.system(size: 12.5, weight: .regular))
                    .foregroundColor(theme.secondaryText)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 4)
            .padding(.bottom, 6)

            // OVERVIEW GROUPED CARD (Matches Image 1!)
            VStack(alignment: .leading, spacing: 8) {
                Text("Overview")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(theme.primaryText)

                VStack(spacing: 0) {
                    // Row 1: Health score (Liquid Glass Status Pill + Progress Bar + Score / 100)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Health score")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text(drive.overallHealthTier == .ok ? "All S.M.A.R.T. checks passed" : drive.overallHealthTier.displayTitle)
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        HStack(spacing: 10) {
                            HStack(spacing: 5) {
                                Circle().fill(tierColor).frame(width: 6, height: 6)
                                Text(drive.overallHealthTier == .ok ? "Healthy" : drive.overallHealthTier.shortBadge)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(tierColor)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .liquidGlass(isDark: theme.isDark, cornerRadius: 999)

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(theme.subtleTrackFill)
                                    Capsule()
                                        .fill(tierColor)
                                        .frame(width: max(4, geo.size.width * CGFloat(max(0, min(100, drive.overallHealthRating))) / 100.0))
                                }
                            }
                            .frame(width: 64, height: 6)

                            Text("\(drive.overallHealthRating)/100")
                                .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(theme.primaryText)
                                .monospacedDigit()
                                .frame(minWidth: 52, alignment: .trailing)
                        }
                    }
                    .padding(.vertical, 11)

                    Divider().overlay(theme.hairline)

                    // Row 2: Wear used + inline orange progress bar
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Wear used")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("\(drive.ssdLifetimeLeftPercent ?? max(0, 100 - wearUsed))% of rated endurance left")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        HStack(spacing: 10) {
                            inlineOrangeBar(fraction: Double(wearUsed) / 100.0, theme: theme)
                            Text("\(wearUsed)%")
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundColor(theme.primaryText)
                                .frame(minWidth: 34, alignment: .trailing)
                        }
                    }
                    .padding(.vertical, 11)

                    Divider().overlay(theme.hairline)

                    // Row 3: Data written
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Data written")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text(drive.totalBytesWritten != nil ? "Over its lifetime" : "Since last boot")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        Text(tbwStr)
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.primaryText)
                    }
                    .padding(.vertical, 11)

                    Divider().overlay(theme.hairline)

                    // Row 4: Temperature
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Temperature")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("Safe below \(viewModel.preferences.tempWarningCelsius) °C")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        Text(tempStr)
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.primaryText)
                    }
                    .padding(.vertical, 11)

                    Divider().overlay(theme.hairline)

                    // Row 5: Free space + inline orange progress bar
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Free space")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("\(StorageFormatter.bytes(drive.availableCapacityBytes, decimals: 1)) of \(StorageFormatter.bytes(drive.totalCapacityBytes, decimals: 0))")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        HStack(spacing: 10) {
                            inlineOrangeBar(fraction: freePct / 100.0, theme: theme)
                            Text("\(freePctInt)%")
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundColor(theme.primaryText)
                                .frame(minWidth: 34, alignment: .trailing)
                        }
                    }
                    .padding(.vertical, 11)
                }
                .padding(.horizontal, 16)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }

            // LIFESPAN GROUPED CARD (Matches Image 1!)
            let primaryYears = proj.ratedRemainingYears ?? proj.industryRemainingYears
            let cappedFrac = min(1.0, max(0.06, primaryYears / 20.0))
            let wearOutText = primaryYears >= 50 ? "50+ yrs" : StorageFormatter.years(primaryYears)

            VStack(alignment: .leading, spacing: 8) {
                Text("Lifespan")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(theme.primaryText)

                VStack(spacing: 0) {
                    // Timeline Block
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Spacer().frame(width: 96)
                            Text("Typical Mac replacement")
                                .font(.system(size: 11, weight: .regular))
                                .italic()
                                .foregroundColor(theme.secondaryText)
                            Spacer()
                            Text("wear-out: \(wearOutText) ›")
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(theme.signalMint)
                        }

                        GeometryReader { geo in
                            let w = geo.size.width
                            ZStack(alignment: .leading) {
                                Capsule().fill(theme.subtleTrackFill).frame(height: 8)
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [theme.signalMint, theme.signalMint.opacity(0.55)],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: max(10, w * CGFloat(cappedFrac)), height: 8)
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .strokeBorder(theme.secondaryText.opacity(0.65), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                                    .background(RoundedRectangle(cornerRadius: 4).fill(theme.primaryText.opacity(0.05)))
                                    .frame(width: max(48, w * 0.16), height: 20)
                                    .offset(x: w * 0.25)
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(theme.primaryText)
                                    .frame(width: 2.5, height: 18)
                            }
                        }
                        .frame(height: 22)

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
                        .font(.system(size: 11, weight: .regular, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                    }
                    .padding(.vertical, 14)

                    Divider().overlay(theme.hairline)

                    // Row: Rated wear-out
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Rated wear-out")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("At \(paceStr)")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        Text(wearOutText)
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.signalMint)
                    }
                    .padding(.vertical, 11)

                    Divider().overlay(theme.hairline)

                    // Row: Real-world ceiling
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Real-world ceiling")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("Before flash is truly worn out")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        Text(StorageFormatter.years(proj.enduranceCeilingRemainingYears))
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.primaryText)
                    }
                    .padding(.vertical, 11)
                }
                .padding(.horizontal, 16)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }

            // CHECKS GROUPED CARD (Outline Icons Only)
            checksListCard(drive: drive, theme: theme)
        } else {
            emptyDriveCard(theme: theme)
        }
    }

    private func inlineOrangeBar(fraction: Double, theme: StudioTheme) -> some View {
        let clamped = max(0.02, min(1.0, fraction))
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(theme.subtleTrackFill)
                Capsule()
                    .fill(theme.signalMint)
                    .frame(width: max(4, geo.size.width * CGFloat(clamped)))
            }
        }
        .frame(width: 84, height: 6)
    }

    private func healthHeroTitle(for drive: DriveSnapshot) -> String {
        switch drive.overallHealthTier {
        case .ok: return "\(drive.volumeName) is healthy"
        case .warning: return "\(drive.volumeName) has minor alerts"
        case .preFail: return "\(drive.volumeName) shows elevated wear"
        case .failed: return "\(drive.volumeName) needs immediate backup"
        case .unknown: return "\(drive.volumeName) detected"
        }
    }

    private func healthHeroSubtitle(drive: DriveSnapshot, proj: LifespanProjection) -> String {
        let pace = StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)
        let yrs = proj.ratedRemainingYears ?? proj.industryRemainingYears
        if yrs >= 20 {
            return "No faults found. At your usual \(pace), it will outlast this Mac by decades."
        }
        return "At your usual \(pace), projected remaining rated lifespan is approximately \(StorageFormatter.years(yrs))."
    }

    private func checksListCard(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let checks = buildHealthChecks(drive: drive)
        let passedCount = checks.filter(\.passed).count

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Checks")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text("\(passedCount) of \(checks.count) passed")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(passedCount == checks.count ? theme.emeraldOk : theme.amberWarn)
            }

            VStack(spacing: 0) {
                ForEach(Array(checks.enumerated()), id: \.offset) { idx, item in
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: item.passed ? "checkmark.circle" : "exclamationmark.triangle")
                            .font(.system(size: 14, weight: .regular))
                            .foregroundColor(item.passed ? theme.emeraldOk : theme.amberWarn)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text(item.detail)
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 10)

                    if idx < checks.count - 1 {
                        Divider().overlay(theme.hairline)
                    }
                }
            }
            .padding(.horizontal, 16)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
        }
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
                detail: tempOK ? "Below your \(tempLimit) °C warning level." : "Above your \(tempLimit) °C thermal threshold.",
                passed: tempOK
            ),
            HealthCheckItem(
                title: "\(freePct)% free APFS headroom",
                detail: freeOK ? "Above the \(freeLimit)% needed for clean wear-levelling." : "Below \(freeLimit)% — freeing space reduces write amplification.",
                passed: freeOK
            )
        ]
    }

    // MARK: - 2. SPEED TEST PAGE (Clean Adaptive Flame Orange Speedometers + Folder Icon + Will It Work? + Results Table)

    private func speedTestSection(theme: StudioTheme) -> some View {
        let res = viewModel.lastBenchmarkResult
        let writeMBs = viewModel.isBenchmarkRunning ? viewModel.liveWriteMBps : (res?.sequentialWriteMBps ?? 0)
        let readMBs = viewModel.isBenchmarkRunning ? viewModel.liveReadMBps : (res?.sequentialReadMBps ?? 0)
        let r4kWrite = viewModel.isBenchmarkRunning ? viewModel.liveRandom4KWriteMBps : (res?.random4KWriteMBps ?? 0)
        let r4kRead = viewModel.isBenchmarkRunning ? viewModel.liveRandom4KReadMBps : (res?.random4KReadMBps ?? 0)
        let maxDialScale = max(7000.0, ceil(max(writeMBs, readMBs) / 1000.0) * 1000.0)
        let ratedTBW = UInt64(max(150_000_000_000_000, (viewModel.selectedDrive?.totalCapacityBytes ?? 512_000_000_000) * 600))
        let wearText = viewModel.benchmarkStressSize.wearImpactPercentText(ratedTBWBytes: ratedTBW)

        return VStack(alignment: .leading, spacing: 18) {
            // CLEAN SPEEDOMETER INSTRUMENT CARD (Adapted to Apple Settings + Flame Orange Language)
            VStack(spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    // Left Speedometer: WRITE (Flame Orange)
                    DiskSpeedometerGauge(
                        title: "WRITE",
                        valueMBps: writeMBs,
                        maxScaleMBps: maxDialScale,
                        random4KMBps: r4kWrite,
                        accent: theme.signalMint,
                        isActive: viewModel.benchmarkPhase == .writingSequential || viewModel.benchmarkPhase == .random4K,
                        theme: theme
                    )

                    // Center Clean Flame Orange START / STOP Circle (Redundant Folder Button Removed!)
                    VStack(spacing: 10) {
                        Button {
                            if viewModel.isBenchmarkRunning {
                                viewModel.stopSpeedBenchmark()
                            } else {
                                viewModel.startSpeedBenchmark()
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            colors: viewModel.isBenchmarkRunning
                                                ? [Color(red: 0.90, green: 0.24, blue: 0.28), Color(red: 0.74, green: 0.14, blue: 0.20)]
                                                : [Color(red: 0.90, green: 0.28, blue: 0.11), Color(red: 0.97, green: 0.56, blue: 0.14)],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 96, height: 96)
                                    .shadow(
                                        color: (viewModel.isBenchmarkRunning ? theme.brandAccent : theme.signalMint).opacity(0.32),
                                        radius: 12,
                                        y: 4
                                    )

                                VStack(spacing: 2) {
                                    if viewModel.isBenchmarkRunning {
                                        ProgressView()
                                            .controlSize(.mini)
                                            .tint(.white)
                                        Text("STOP")
                                            .font(.system(size: 13, weight: .semibold))
                                            .tracking(0.6)
                                            .foregroundColor(.white)
                                    } else {
                                        Text("SPEED TEST")
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundColor(Color.white.opacity(0.85))
                                        Text("START")
                                            .font(.system(size: 14, weight: .bold))
                                            .tracking(0.6)
                                            .foregroundColor(.white)
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()

                        Text(viewModel.isBenchmarkRunning ? "\(viewModel.benchmarkPhase.rawValue) · \(Int(viewModel.benchmarkProgress * 100))%" : "F_NOCACHE")
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundColor(viewModel.isBenchmarkRunning ? theme.signalMint : theme.secondaryText)
                            .lineLimit(1)
                    }
                    .frame(width: 112)

                    // Right Speedometer: READ (Warm Amber-Gold / System Blue accent)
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

                // Clean Grouped Config Rows
                HStack(alignment: .center, spacing: 12) {
                    Text("Stress size")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    HStack(spacing: 3) {
                        ForEach(BenchmarkStressSize.allCases) { sz in
                            let active = viewModel.benchmarkStressSize == sz
                            let shortLabel = sz == .quick256MB ? "256 MB" : (sz == .standard1GB ? "1 GB" : "4 GB")
                            Button {
                                viewModel.benchmarkStressSize = sz
                            } label: {
                                Text(shortLabel)
                                    .font(.system(size: 11.5, weight: active ? .semibold : .regular, design: .monospaced))
                                    .foregroundColor(active ? .white : theme.secondaryText)
                                    .padding(.horizontal, 11)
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
                            .disabled(viewModel.isBenchmarkRunning)
                            .pointingHandCursor()
                        }
                    }
                    .padding(3)
                    .liquidGlass(isDark: theme.isDark, cornerRadius: 999)
                }

                Divider().overlay(theme.hairline)

                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Target folder")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(theme.primaryText)
                        Text("\(viewModel.benchmarkTargetURL?.path ?? viewModel.benchmarkTargetDisplayName) · \(wearText)")
                            .font(.system(size: 11))
                            .foregroundColor(theme.secondaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Button {
                        viewModel.chooseBenchmarkFolder()
                    } label: {
                        Label("Choose…", systemImage: "folder")
                            .font(.system(size: 11.5, weight: .medium))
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

                if let err = viewModel.benchmarkErrorMessage {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle")
                            .foregroundColor(theme.brandAccent)
                        Text(err)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(theme.brandAccent)
                    }
                }
            }
            .padding(16)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)

            // "Will It Work?" CODEC & FORMAT CHECKMARK MATRIX
            willItWorkMatrixCard(writeMBs: writeMBs, readMBs: readMBs, hasResult: res != nil || viewModel.isBenchmarkRunning, theme: theme)

            // MULTI-RUN TEST RESULTS TABLE
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Test Results")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    if !viewModel.benchmarkHistory.isEmpty {
                        Button("Clear") {
                            viewModel.clearBenchmarkHistory()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                VStack(spacing: 0) {
                    HStack(spacing: 6) {
                        Text("Time").frame(width: 62, alignment: .leading)
                        Text("Drive").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Size").frame(width: 50, alignment: .trailing)
                        Text("Write").frame(width: 78, alignment: .trailing)
                        Text("Read").frame(width: 78, alignment: .trailing)
                        Text("4K W").frame(width: 62, alignment: .trailing)
                        Text("4K R").frame(width: 62, alignment: .trailing)
                        Text("Temp Δ").frame(width: 52, alignment: .trailing)
                    }
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(theme.secondaryText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)

                    Divider().overlay(theme.hairline)

                    if viewModel.benchmarkHistory.isEmpty {
                        Text("No test results yet — press START between the speedometers above.")
                            .font(.system(size: 12))
                            .foregroundColor(theme.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 18)
                    } else {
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
                                    .fontWeight(.semibold)
                                Text(String(format: "%.0f MB/s", run.sequentialReadMBps))
                                    .frame(width: 78, alignment: .trailing)
                                    .foregroundColor(theme.systemBlueAccent)
                                    .fontWeight(.semibold)
                                Text(String(format: "%.1f", run.random4KWriteMBps))
                                    .frame(width: 62, alignment: .trailing)
                                    .foregroundColor(theme.primaryText)
                                Text(String(format: "%.1f", run.random4KReadMBps))
                                    .frame(width: 62, alignment: .trailing)
                                    .foregroundColor(theme.primaryText)
                                Text(tempDeltaText(run))
                                    .frame(width: 52, alignment: .trailing)
                                    .foregroundColor(theme.secondaryText)
                            }
                            .font(.system(size: 11.5, weight: .regular, design: .monospaced))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)

                            if idx < viewModel.benchmarkHistory.count - 1 {
                                Divider().overlay(theme.hairline)
                            }
                        }
                    }
                }
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }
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
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text("See \"How Fast?\" in the right sidebar")
                    .font(.system(size: 11.5))
                    .foregroundColor(theme.secondaryText)
            }

            VStack(spacing: 0) {
                HStack(spacing: 4) {
                    Text("").frame(width: 82, alignment: .leading)
                    Text("RAW (5:1)").frame(maxWidth: .infinity)
                    Text("ProRes 422 HQ").frame(maxWidth: .infinity)
                    Text("H.265").frame(maxWidth: .infinity)
                }
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(theme.primaryText)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 4)

                HStack(spacing: 4) {
                    Text("Format").frame(width: 82, alignment: .leading)
                    Group {
                        Text("Write").frame(maxWidth: .infinity)
                        Text("Read").frame(maxWidth: .infinity)
                    }
                    Group {
                        Text("Write").frame(maxWidth: .infinity)
                        Text("Read").frame(maxWidth: .infinity)
                    }
                    Group {
                        Text("Write").frame(maxWidth: .infinity)
                        Text("Read").frame(maxWidth: .infinity)
                    }
                }
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(theme.secondaryText)
                .padding(.horizontal, 12)
                .padding(.bottom, 6)

                Divider().overlay(theme.hairline)

                ForEach(Array(rows.enumerated()), id: \.offset) { idx, row in
                    HStack(spacing: 4) {
                        Text(row.format)
                            .font(.system(size: 11.5, weight: .regular, design: .monospaced))
                            .foregroundColor(theme.primaryText)
                            .frame(width: 82, alignment: .leading)

                        codecCheckCell(req: row.rawMBps, measured: writeMBs, hasResult: hasResult, theme: theme)
                        codecCheckCell(req: row.rawMBps, measured: readMBs, hasResult: hasResult, theme: theme)
                        codecCheckCell(req: row.proResMBps, measured: writeMBs, hasResult: hasResult, theme: theme)
                        codecCheckCell(req: row.proResMBps, measured: readMBs, hasResult: hasResult, theme: theme)
                        codecCheckCell(req: row.h265MBps, measured: writeMBs, hasResult: hasResult, theme: theme)
                        codecCheckCell(req: row.h265MBps, measured: readMBs, hasResult: hasResult, theme: theme)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        idx % 2 == 0
                            ? (theme.isDark ? Color.white.opacity(0.025) : Color.black.opacity(0.02))
                            : Color.clear
                    )
                }
            }
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
        }
    }

    @ViewBuilder
    private func codecCheckCell(req: Double?, measured: Double, hasResult: Bool, theme: StudioTheme) -> some View {
        if let req {
            if !hasResult || measured <= 0 {
                Text("—")
                    .font(.system(size: 11.5))
                    .foregroundColor(theme.secondaryText.opacity(0.45))
                    .frame(maxWidth: .infinity)
            } else if measured >= req {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(theme.emeraldOk)
                    .frame(maxWidth: .infinity)
            } else {
                Image(systemName: "xmark")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(theme.brandAccent)
                    .frame(maxWidth: .infinity)
            }
        } else {
            Text("—")
                .font(.system(size: 11.5))
                .foregroundColor(theme.secondaryText.opacity(0.45))
                .frame(maxWidth: .infinity)
        }
    }

    private func tempDeltaText(_ run: DiskSpeedBenchmarkResult) -> String {
        guard let t0 = run.startTempCelsius, let t1 = run.endTempCelsius else { return "—" }
        let d = t1 - t0
        return d >= 0 ? "+\(d)°C" : "\(d)°C"
    }

    // MARK: - 3. S.M.A.R.T. & SNAPSHOTS PAGE (Clean Apple Settings Grouped Cards)

    @ViewBuilder
    private func smartDetailsSection(theme: StudioTheme) -> some View {
        if let drive = viewModel.selectedDrive {
            // Full-Width Liquid Glass Action Pill Bar (Matches Image 2 + Image 5 Reference!)
            HStack(spacing: 6) {
                LiquidGlassPillButton(
                    title: "Log Snapshot",
                    icon: "camera",
                    isPrimary: true,
                    theme: theme
                ) {
                    viewModel.logManualSnapshot()
                }

                Rectangle()
                    .fill(theme.hairline)
                    .frame(width: 1, height: 18)
                    .padding(.horizontal, 2)

                LiquidGlassPillButton(
                    title: "Decode smartctl",
                    icon: "doc.text.magnifyingglass",
                    theme: theme
                ) {
                    viewModel.isShowingSmartctlSheet = true
                }

                LiquidGlassPillButton(
                    title: "Copy 2x PNG",
                    icon: "photo",
                    theme: theme
                ) {
                    viewModel.copyHealthCardPNGToClipboard()
                }

                LiquidGlassPillButton(
                    title: "Export .md",
                    icon: "square.and.arrow.up",
                    theme: theme
                ) {
                    viewModel.exportDiagnosticReportToDisk()
                }
            }
            .padding(5)
            .liquidGlass(isDark: theme.isDark, cornerRadius: 999)

            // S.M.A.R.T. Attributes Grouped Card
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("S.M.A.R.T. Attributes")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("\(drive.indicators.count) attributes")
                        .font(.system(size: 11.5))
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
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundColor(theme.secondaryText)
                                        .frame(width: 12)

                                    Text(attr.name)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(theme.primaryText)

                                    Spacer()

                                    Text(attr.formattedValue)
                                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                        .foregroundColor(theme.primaryText)

                                    HealthStatusPill(tier: attr.status, theme: theme)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()

                            if expanded {
                                Text(attr.plainExplanation)
                                    .font(.system(size: 11.5))
                                    .foregroundColor(theme.secondaryText)
                                    .padding(.leading, 22)
                                    .padding(.bottom, 4)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, 10)

                        if idx < drive.indicators.count - 1 {
                            Divider().overlay(theme.hairline)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }

            // Saved Wear Snapshots Grouped Card
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Wear Snapshots")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("\(viewModel.historyForSelectedDrive.count) recorded")
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                }

                VStack(spacing: 0) {
                    ForEach(Array(viewModel.historyForSelectedDrive.reversed().enumerated()), id: \.element.id) { idx, snap in
                        HStack(spacing: 12) {
                            Text(Self.dateTimeFormatter.string(from: snap.capturedAt))
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(theme.secondaryText)
                            Spacer()
                            Text("Health \(snap.overallHealthRating)%")
                                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                .foregroundColor(theme.emeraldOk)
                            if let tbw = snap.totalBytesWritten {
                                Text(StorageFormatter.bytes(tbw))
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundColor(theme.primaryText)
                            }
                            if let temp = snap.temperatureCelsius {
                                Text("\(temp) °C")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundColor(theme.secondaryText)
                            }
                        }
                        .padding(.vertical, 9)

                        if idx < viewModel.historyForSelectedDrive.count - 1 {
                            Divider().overlay(theme.hairline)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }
        } else {
            emptyDriveCard(theme: theme)
        }
    }

    // MARK: - 4. ACTIVITY & SYSTEM PAGE (Clean Apple Settings Grouped Cards)

    private func activitySystemSection(theme: StudioTheme) -> some View {
        let rt = viewModel.runtime
        let writers = viewModel.topWriters
        let maxBytes = max(1, writers.map(\.bytesWritten).max() ?? 1)

        return VStack(alignment: .leading, spacing: 18) {
            if let rt {
                VStack(alignment: .leading, spacing: 8) {
                    Text("System Runtime")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)

                    VStack(spacing: 0) {
                        systemMetricRow("Processor", sub: "\(rt.cpuCoreCount) cores · native arm64", value: rt.chipBrand, theme: theme)
                        Divider().overlay(theme.hairline)
                        systemMetricRow("Unified memory", sub: "macOS \(rt.macOSVersion.isEmpty ? "13.0+" : rt.macOSVersion)", value: StorageFormatter.bytes(rt.physicalRAMBytes, decimals: 0), theme: theme)
                        Divider().overlay(theme.hairline)
                        systemMetricRow("Swap used", sub: rt.swapUsedBytes > 2_000_000_000 ? "Elevated swap increases SSD wear" : "Healthy low swap pressure", value: StorageFormatter.bytes(rt.swapUsedBytes), valueColor: rt.swapUsedBytes > 2_000_000_000 ? theme.amberWarn : theme.primaryText, theme: theme)
                        Divider().overlay(theme.hairline)
                        systemMetricRow("System uptime", sub: rt.isEmbeddedSmartctl ? "Built-in smartctl 7.5" : "Apple IOKit native", value: rt.formattedUptime, theme: theme)
                    }
                    .padding(.horizontal, 16)
                    .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Top App Disk Writers")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("\(writers.count) active")
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                }

                VStack(spacing: 0) {
                    if writers.isEmpty {
                        Text("No process write telemetry reported yet. Click Refresh to sample running processes.")
                            .font(.system(size: 12))
                            .foregroundColor(theme.secondaryText)
                            .padding(.vertical, 16)
                    } else {
                        ForEach(Array(writers.prefix(12).enumerated()), id: \.element.id) { idx, proc in
                            let frac = Double(proc.bytesWritten) / Double(maxBytes)
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(proc.processName)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(theme.primaryText)
                                    Text("PID \(proc.pid)")
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(theme.secondaryText)
                                }
                                Spacer()
                                inlineOrangeBar(fraction: frac, theme: theme)
                                Text(StorageFormatter.bytes(proc.bytesWritten))
                                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                    .foregroundColor(theme.primaryText)
                                    .frame(minWidth: 74, alignment: .trailing)
                            }
                            .padding(.vertical, 10)

                            if idx < min(12, writers.count) - 1 {
                                Divider().overlay(theme.hairline)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
            }
        }
    }

    private func systemMetricRow(_ title: String, sub: String, value: String, valueColor: Color? = nil, theme: StudioTheme) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(theme.primaryText)
                Text(sub)
                    .font(.system(size: 11.5))
                    .foregroundColor(theme.secondaryText)
            }
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundColor(valueColor ?? theme.primaryText)
        }
        .padding(.vertical, 11)
    }

    private func emptyDriveCard(theme: StudioTheme) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "internaldrive")
                .font(.system(size: 24, weight: .regular))
                .foregroundColor(theme.secondaryText)
            Text("Loading SSD Telemetry…")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(theme.primaryText)
        }
        .frame(maxWidth: .infinity)
        .padding(36)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
    }

    // MARK: - Decode smartctl Sheet

    private func smartctlDecoderSheet(theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Decode Pasted `smartctl` Report")
                        .font(.system(size: 14, weight: .semibold))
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
