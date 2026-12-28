import AppKit
import PulseDiskCore
import SwiftUI

private final class MainViewUIStateBox: ObservableObject {
    @Published var expandedSmartAttributeID: String? = nil
    @Published var isRightInspectorVisible: Bool = true
    @Published var isHealthBreakdownExpanded: Bool = false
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

                    if let update = viewModel.availableUpdate {
                        updateAvailableBanner(update: update, theme: theme)
                        Rectangle().fill(theme.hairline).frame(height: 1)
                    }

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
            HStack(spacing: 12) {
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
            }
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                viewModel.onToggleZoomRequested?()
            }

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

    private func updateAvailableBanner(update: AvailableAppUpdate, theme: StudioTheme) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 13.5))
                .foregroundColor(theme.signalMint)
            Text("PulseDisk v\(update.version) is available")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(theme.primaryText)
            Text("· Free open-source update on GitHub")
                .font(.system(size: 11.5))
                .foregroundColor(theme.secondaryText)
                .lineLimit(1)
            Spacer()
            Button(viewModel.isInstallingUpdate ? "Updating…" : viewModel.updateActionButtonTitle) {
                viewModel.installAvailableUpdate()
            }
            .buttonStyle(.borderedProminent)
            .tint(theme.signalMint)
            .controlSize(.small)
            .disabled(viewModel.isInstallingUpdate)
            Button("Notes") {
                NSWorkspace.shared.open(update.releaseURL)
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(viewModel.isInstallingUpdate)
            Button {
                viewModel.dismissUpdateBanner()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(theme.secondaryText)
            }
            .buttonStyle(.plain)
            .help("Dismiss")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(theme.signalMint.opacity(theme.isDark ? 0.14 : 0.08))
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
                                Slider(
                                    value: Binding(
                                        get: { viewModel.preferences.customOwnedDays },
                                        set: { viewModel.preferences.customOwnedDays = ($0 / 15.0).rounded() * 15.0 }
                                    ),
                                    in: 30...3650
                                )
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
                                Slider(
                                    value: Binding(
                                        get: { viewModel.preferences.scenarioWriteGBPerDay },
                                        set: { viewModel.preferences.scenarioWriteGBPerDay = ($0 / 5.0).rounded() * 5.0 }
                                    ),
                                    in: 10...500
                                )
                                .tint(theme.signalMint)
                            }
                        }
                        .padding(.vertical, 10)

                        Divider().overlay(theme.hairline)

                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .center) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Rated TBW")
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundColor(theme.primaryText)
                                    Text("Use \(Int(viewModel.preferences.customRatedTBW)) TBW manufacturer spec")
                                        .font(.system(size: 11))
                                        .foregroundColor(theme.secondaryText)
                                }
                                Spacer(minLength: 8)
                                LiquidGlassToggle(isOn: $viewModel.preferences.useCustomRatedTBW, theme: theme)
                            }
                            if viewModel.preferences.useCustomRatedTBW {
                                Slider(
                                    value: Binding(
                                        get: { viewModel.preferences.customRatedTBW },
                                        set: { viewModel.preferences.customRatedTBW = ($0 / 50.0).rounded() * 50.0 }
                                    ),
                                    in: 150...4000
                                )
                                .tint(theme.signalMint)
                            }
                        }
                        .padding(.vertical, 10)

                        if viewModel.preferences.useCustomOwnedDays
                            || viewModel.preferences.useScenarioWriteOverride
                            || viewModel.preferences.useCustomRatedTBW {
                            Divider().overlay(theme.hairline)
                            Button {
                                viewModel.resetTrajectoryCalibration()
                            } label: {
                                Text("Reset What-if Overrides")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(theme.signalMint)
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.vertical, 8)
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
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
            let hasSmartHealth = drive.overallHealthTier != .unknown
            let tbwStr: String = {
                if let total = drive.totalBytesWritten {
                    return StorageFormatter.bytes(total, decimals: 1)
                }
                if drive.bootBytesWritten > 0 {
                    return StorageFormatter.bytes(drive.bootBytesWritten, decimals: 1)
                }
                return "N/A"
            }()
            let tbwSubtitle: String = {
                if drive.totalBytesWritten != nil { return "Over its lifetime" }
                if drive.bootBytesWritten > 0 { return "Since last boot" }
                return "Not reported"
            }()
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
                    // Row 1: Health score (Expandable Breakdown + Liquid Glass Status Pill + Progress Bar + Score / 100)
                    VStack(alignment: .leading, spacing: 0) {
                        Button {
                            guard hasSmartHealth, !(drive.healthBreakdown ?? []).isEmpty else { return }
                            withAnimation(.easeInOut(duration: 0.16)) {
                                uiState.isHealthBreakdownExpanded.toggle()
                            }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 5) {
                                        Text("Health score")
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundColor(theme.primaryText)
                                        if hasSmartHealth && !(drive.healthBreakdown ?? []).isEmpty {
                                            Image(systemName: uiState.isHealthBreakdownExpanded ? "chevron.down" : "chevron.right")
                                                .font(.system(size: 9.5, weight: .semibold))
                                                .foregroundColor(theme.secondaryText.opacity(0.8))
                                        }
                                    }
                                    let healthSub: String = {
                                        if !hasSmartHealth { return drive.overallHealthTier.displayTitle }
                                        if drive.overallHealthTier == .ok {
                                            if let life = drive.ssdLifetimeLeftPercent {
                                                return "No faults · \(life)% wear life left"
                                            }
                                            return "All S.M.A.R.T. checks passed"
                                        }
                                        return drive.overallHealthTier.displayTitle
                                    }()
                                    Text(healthSub)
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
                                            .lineLimit(1)
                                    }
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .liquidGlass(isDark: theme.isDark, cornerRadius: 999)

                                    if hasSmartHealth {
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
                                            .lineLimit(1)
                                            .fixedSize(horizontal: true, vertical: false)
                                            .frame(minWidth: 52, alignment: .trailing)
                                    } else {
                                        Text("No S.M.A.R.T.")
                                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                                            .foregroundColor(theme.secondaryText)
                                            .lineLimit(1)
                                            .fixedSize(horizontal: true, vertical: false)
                                    }
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .padding(.vertical, 11)

                        if uiState.isHealthBreakdownExpanded, let items = drive.healthBreakdown, !items.isEmpty {
                            VStack(spacing: 6) {
                                ForEach(items) { item in
                                    HStack(spacing: 8) {
                                        Circle()
                                            .fill(theme.tierColor(item.status))
                                            .frame(width: 5.5, height: 5.5)
                                        Text(item.label)
                                            .font(.system(size: 11.5, weight: .medium))
                                            .foregroundColor(theme.primaryText)
                                        Text("· \(item.detail)")
                                            .font(.system(size: 11))
                                            .foregroundColor(theme.secondaryText)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                        Spacer()
                                        Text(item.deduction == 0 ? "0 pts" : "-\(item.deduction) pts")
                                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                            .foregroundColor(item.deduction == 0 ? theme.emeraldOk : theme.tierColor(item.status))
                                    }
                                }
                                if let dual = drive.dualSourceVerification, dual != .singleSource {
                                    HStack(spacing: 6) {
                                        Image(systemName: dual == .verified ? "checkmark.seal" : "exclamationmark.triangle")
                                            .font(.system(size: 10.5))
                                            .foregroundColor(dual == .verified ? theme.emeraldOk : theme.amberWarn)
                                        Text(dual == .verified
                                             ? "Cross-verified: Apple IOKit NVMe & smartctl 7.5 readings agree"
                                             : (drive.dualSourceMismatchDetail ?? "Dual-source reading discrepancy detected"))
                                            .font(.system(size: 10.5))
                                            .foregroundColor(theme.secondaryText)
                                        Spacer()
                                    }
                                    .padding(.top, 2)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 9)
                            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.subtleTrackFill))
                            .padding(.bottom, 10)
                        }
                    }

                    Divider().overlay(theme.hairline)

                    // Row 2: Wear used + inline orange progress bar (only when S.M.A.R.T. reports wear)
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Wear used")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            if let wearUsed = drive.percentageUsed {
                                Text(wearUsed > 100
                                     ? "\(wearUsed - 100)% past manufacturer rated TBW"
                                     : "\(drive.ssdLifetimeLeftPercent ?? max(0, 100 - wearUsed))% of rated endurance left")
                                    .font(.system(size: 11.5))
                                    .foregroundColor(theme.secondaryText)
                            } else {
                                Text(drive.lifetimeLevel.plainSummary)
                                    .font(.system(size: 11.5))
                                    .foregroundColor(theme.secondaryText)
                            }
                        }
                        Spacer()
                        if let wearUsed = drive.percentageUsed {
                            HStack(spacing: 10) {
                                inlineOrangeBar(fraction: Double(wearUsed) / 100.0, theme: theme)
                                Text("\(wearUsed)%")
                                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                    .foregroundColor(theme.primaryText)
                                    .frame(minWidth: 34, alignment: .trailing)
                            }
                        } else {
                            Text("N/A")
                                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                .foregroundColor(theme.secondaryText)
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
                            Text(tbwSubtitle)
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        Text(tbwStr)
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(tbwStr == "N/A" ? theme.secondaryText : theme.primaryText)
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
                            Text(drive.hasKnownFreeSpace
                                 ? "\(StorageFormatter.bytes(drive.availableCapacityBytes, decimals: 1)) of \(StorageFormatter.bytes(drive.volumeCapacityBytes ?? drive.totalCapacityBytes, decimals: 0))"
                                 : "No mounted volume on this drive")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        HStack(spacing: 10) {
                            inlineOrangeBar(fraction: freePct / 100.0, theme: theme)
                            Text(drive.hasKnownFreeSpace ? "\(freePctInt)%" : "—")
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

            // UNIFIED TBW & LIFESPAN CARD (Shown only when S.M.A.R.T. wear or lifetime writes are available)
            if drive.percentageUsed != nil || drive.totalBytesWritten != nil {
                tbwAndLifespanCard(drive: drive, proj: proj, paceStr: paceStr, theme: theme)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("S.M.A.R.T. Telemetry")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)

                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "cable.connector")
                            .font(.system(size: 16, weight: .regular))
                            .foregroundColor(theme.systemBlueAccent)
                            .padding(.top, 2)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(drive.completeness == .usbBridgeBlocked
                                 ? "S.M.A.R.T. is blocked over this USB bridge"
                                 : "Hardware wear telemetry is unavailable")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("macOS's built-in USB storage driver does not pass S.M.A.R.T. commands to most USB enclosures (including Realtek, JMicron, and ASMedia bridges). This is an OS/enclosure limitation — not a failing SSD. Thunderbolt 3/4/5 enclosures expose native NVMe S.M.A.R.T. automatically; free space and Speed Test still work normally.")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
                }
            }

            // CHECKS GROUPED CARD (Outline Icons Only)
            checksListCard(drive: drive, theme: theme)
        } else {
            emptyDriveCard(theme: theme)
        }
    }

    private func tbwAndLifespanCard(
        drive: DriveSnapshot,
        proj: LifespanProjection,
        paceStr: String,
        theme: StudioTheme
    ) -> some View {
        let writtenBytes = drive.totalBytesWritten ?? drive.bootBytesWritten
        let expectedTBWText = StorageFormatter.bytes(proj.expectedTBWBytes, decimals: 0)
        let remainingTBWText = StorageFormatter.bytes(proj.remainingTBWBytes, decimals: 0)
        let consumedFrac = min(1.0, max(0.015, proj.tbwConsumedPercent / 100.0))
        let consumedPctText = proj.tbwConsumedPercent < 10
            ? String(format: "%.1f%%", proj.tbwConsumedPercent)
            : String(format: "%.0f%%", proj.tbwConsumedPercent)
        let dwpdText = proj.dwpd.map { String(format: "%.2f DWPD", $0) } ?? "—"
        let timelineYears = proj.expectedRemainingYears
        let timelineFrac = min(1.0, max(0.06, timelineYears / 20.0))
        let timelineLabel = timelineYears >= 50 ? "50+ yrs ›" : StorageFormatter.years(timelineYears)
        let intensityColor: Color = {
            switch proj.writeIntensity {
            case .light: return theme.emeraldOk
            case .normal: return theme.systemBlueAccent
            case .heavy: return theme.amberWarn
            }
        }()
        let showActivityShortcut = proj.writeIntensity == .heavy
            || ((viewModel.runtime?.swapUsedBytes ?? 0) > 2_000_000_000)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("TBW & Lifespan")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(theme.primaryText)
                if proj.ratedEstimateIsRough && !viewModel.preferences.useCustomRatedTBW {
                    Text("Rough (<5% wear)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(theme.secondaryText)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(theme.subtleTrackFill))
                }
                Spacer()
                Text(proj.expectedTBWSourceLabel)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(theme.secondaryText)
            }

            VStack(spacing: 0) {
                // 1. Visual TBW Budget Bar
                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("\(StorageFormatter.bytes(writtenBytes, decimals: 1)) written")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.primaryText)
                        Text("of \(expectedTBWText) expected")
                            .font(.system(size: 11.5))
                            .foregroundColor(theme.secondaryText)
                        Spacer()
                        Text("\(consumedPctText) used")
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundColor(proj.tbwConsumedPercent >= 80 ? theme.amberWarn : theme.signalMint)
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(theme.subtleTrackFill)
                            Capsule()
                                .fill(
                                    LinearGradient(
                                        colors: proj.tbwConsumedPercent >= 80
                                            ? [theme.amberWarn, theme.brandAccent]
                                            : [theme.signalMint, theme.signalMint.opacity(0.65)],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: max(6, geo.size.width * CGFloat(consumedFrac)))
                        }
                    }
                    .frame(height: 7)

                    HStack {
                        Text("\(remainingTBWText) remaining before \(expectedTBWText) benchmark")
                            .font(.system(size: 11))
                            .foregroundColor(theme.secondaryText)
                        Spacer()
                        Text("~\(StorageFormatter.years(proj.expectedRemainingYears))")
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.primaryText)
                    }
                }
                .padding(.vertical, 12)

                Divider().overlay(theme.hairline)

                // 2. 20-Year Mac Replacement Lifespan Timeline (Aligned to Expected TBW Horizon)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Spacer().frame(width: 96)
                        Text("Typical Mac replacement")
                            .font(.system(size: 11, weight: .regular))
                            .italic()
                            .foregroundColor(theme.secondaryText)
                        Spacer()
                        Text("expected TBW: \(timelineLabel)")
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
                                .frame(width: max(10, w * CGFloat(timelineFrac)), height: 8)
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
                .padding(.vertical, 12)

                Divider().overlay(theme.hairline)

                // 3. Expected Rated TBW vs. Drive-Implied Horizon
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Expected rated TBW")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(theme.primaryText)
                        if let imp = proj.impliedRatedTBWBytes, imp != proj.expectedTBWBytes {
                            let impYearsText = proj.ratedRemainingYears.map { " (~\(StorageFormatter.years($0))\(proj.ratedEstimateIsRough ? ", rough" : ""))" } ?? ""
                            Text("Drive-implied from \(drive.percentageUsed ?? 0)% wear: \(StorageFormatter.bytes(imp, decimals: 1))\(impYearsText)")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        } else {
                            Text(proj.expectedTBWSourceLabel)
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                    }
                    Spacer()
                    Text(expectedTBWText)
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundColor(theme.primaryText)
                }
                .padding(.vertical, 10)

                Divider().overlay(theme.hairline)

                // 4. Real-World Flash Ceiling
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Real-world flash ceiling")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(theme.primaryText)
                        Text("Before flash is truly worn out · ~\(StorageFormatter.bytes(proj.enduranceCeilingTBWBytes, decimals: 1))")
                            .font(.system(size: 11.5))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    Text(StorageFormatter.years(proj.enduranceCeilingRemainingYears))
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .foregroundColor(theme.primaryText)
                }
                .padding(.vertical, 10)

                Divider().overlay(theme.hairline)

                // 5. Annual Write Pace, Intensity & DWPD
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("Write pace & intensity")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text(proj.writeIntensity.rawValue)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(intensityColor)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(intensityColor.opacity(theme.isDark ? 0.18 : 0.12)))
                        }
                        Text("\(paceStr) · \(dwpdText) · \(proj.writeIntensity.guidance)")
                            .font(.system(size: 11.5))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 3) {
                        Text("\(StorageFormatter.bytes(proj.annualProjectedWriteBytes, decimals: 1))/yr")
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.primaryText)
                        if showActivityShortcut {
                            Button {
                                viewModel.activeSection = .activity
                            } label: {
                                Text("Inspect Writers ›")
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundColor(theme.signalMint)
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                }
                .padding(.vertical, 10)

                if proj.totalDriveWrites != nil || proj.readToWriteRatio != nil {
                    Divider().overlay(theme.hairline)

                    // 6. Total Drive Writes & Read/Write Ratio
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Drive write cycles & R/W ratio")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(theme.primaryText)
                            Text("Full-capacity write cycles · reads cause virtually zero flash wear")
                                .font(.system(size: 11.5))
                                .foregroundColor(theme.secondaryText)
                        }
                        Spacer()
                        HStack(spacing: 8) {
                            if let dw = proj.totalDriveWrites {
                                Text(String(format: "%.1f×", dw))
                                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                    .foregroundColor(theme.primaryText)
                            }
                            if let rw = proj.readToWriteRatio {
                                Text(String(format: "%.1f:1 R/W", rw))
                                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                    .foregroundColor(theme.secondaryText)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(theme.subtleTrackFill))
                            }
                        }
                    }
                    .padding(.vertical, 10)
                }
            }
            .padding(.horizontal, 16)
            .liquidGlassCard(isDark: theme.isDark, cornerRadius: 12)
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
        if drive.overallHealthTier == .unknown {
            if drive.hasKnownFreeSpace && drive.freeSpacePercent < viewModel.preferences.freeSpaceWarningPercent {
                let freePct = Int(drive.freeSpacePercent.rounded(.down))
                return "S.M.A.R.T. health isn't available over this USB bridge. Free space is low (\(freePct)%) — freeing space helps prevent slowdowns."
            }
            return "S.M.A.R.T. health isn't exposed over this USB bridge on macOS. Free space and Speed Test still work normally."
        }
        if drive.overallHealthTier != .ok {
            if let alert = drive.findings.first(where: { $0.severity == drive.overallHealthTier }) ?? drive.findings.first {
                return alert.title + ". Review the checks below."
            }
            return "One or more health checks need attention. Review the checks below."
        }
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
                if checks.isEmpty {
                    Text("No S.M.A.R.T. checks available")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(theme.secondaryText)
                } else {
                    Text("\(passedCount) of \(checks.count) passed")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(passedCount == checks.count ? theme.emeraldOk : theme.amberWarn)
                }
            }

            VStack(spacing: 0) {
                if checks.isEmpty {
                    Text("This drive did not report S.M.A.R.T. counters or a mounted volume to check.")
                        .font(.system(size: 12))
                        .foregroundColor(theme.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 12)
                } else {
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

    /// Uses the SAME rules as `DriveHealthEvaluator`, and only lists checks the drive actually reported
    /// (a missing value is never shown as a pass).
    private func buildHealthChecks(drive: DriveSnapshot) -> [HealthCheckItem] {
        var items: [HealthCheckItem] = []

        if let cw = drive.criticalWarningBits {
            let sev = DriveHealthEvaluator.criticalWarningSeverity(cw)
            items.append(HealthCheckItem(
                title: cw == 0 ? "No critical warnings" : String(format: "Critical warning 0x%02X", cw),
                detail: cw == 0 ? "The controller reports no hardware alarms."
                    : (sev == .warning ? "Temporary alarm (usually heat). It clears once the drive cools." : "The controller reports a serious fault. Back up now."),
                passed: cw == 0
            ))
        }

        if let spare = drive.availableSparePercent {
            let threshold = drive.availableSpareThresholdPercent ?? 10
            let sev = DriveHealthEvaluator.spareSeverity(spare: spare, threshold: threshold)
            items.append(HealthCheckItem(
                title: "Spare blocks at \(spare)%",
                detail: sev == .ok ? "Reserve flash for replacing worn cells is healthy." : "Reserve flash is being used up. Keep backups current.",
                passed: sev == .ok
            ))
        }

        if let media = drive.mediaAndIntegrityErrors {
            items.append(HealthCheckItem(
                title: "\(media) media integrity errors",
                detail: media == 0 ? "No data has failed an integrity check." : "Some data failed integrity checks. Back up important files.",
                passed: media == 0
            ))
        }

        let sata: [(String, UInt64?)] = [
            ("reallocated sectors", drive.reallocatedSectors),
            ("uncorrectable errors", drive.reportedUncorrectable),
            ("pending sectors", drive.pendingSectors),
            ("offline uncorrectable sectors", drive.offlineUncorrectable)
        ]
        for (name, value) in sata {
            guard let v = value else { continue }
            items.append(HealthCheckItem(
                title: "\(v) \(name)",
                detail: v == 0 ? "None reported by the drive." : "A sign of failing media. Back up and watch whether it grows.",
                passed: v == 0
            ))
        }

        if let failing = drive.failingAttributes, !failing.isEmpty {
            items.append(HealthCheckItem(
                title: "Past failure threshold",
                detail: "The drive flags: \(failing.joined(separator: ", ")).",
                passed: false
            ))
        }

        if let temp = drive.temperatureCelsius {
            let limit = viewModel.preferences.tempWarningCelsius
            items.append(HealthCheckItem(
                title: "\(temp) °C drive temperature",
                detail: temp < limit ? "Below your \(limit) °C warning level." : "Above your \(limit) °C warning level.",
                passed: temp < limit
            ))
        }

        if drive.hasKnownFreeSpace {
            let freePct = Int(drive.freeSpacePercent.rounded(.down))
            let freeLimit = Int(viewModel.preferences.freeSpaceWarningPercent)
            let ok = drive.freeSpacePercent >= viewModel.preferences.freeSpaceWarningPercent
            items.append(HealthCheckItem(
                title: "\(freePct)% free space",
                detail: ok ? "Above the \(freeLimit)% needed for clean wear-levelling." : "Below \(freeLimit)%. Freeing space reduces extra wear.",
                passed: ok
            ))
        }

        return items
    }

    // MARK: - 2. SPEED TEST PAGE (Clean Adaptive Flame Orange Speedometers + Folder Icon + Will It Work? + Results Table)

    private func speedTestSection(theme: StudioTheme) -> some View {
        let res = viewModel.lastBenchmarkResult
        let writeMBs = viewModel.isBenchmarkRunning ? viewModel.liveWriteMBps : (res?.sequentialWriteMBps ?? 0)
        let readMBs = viewModel.isBenchmarkRunning ? viewModel.liveReadMBps : (res?.sequentialReadMBps ?? 0)
        let r4kWrite = viewModel.isBenchmarkRunning ? viewModel.liveRandom4KWriteMBps : (res?.random4KWriteMBps ?? 0)
        let r4kRead = viewModel.isBenchmarkRunning ? viewModel.liveRandom4KReadMBps : (res?.random4KReadMBps ?? 0)
        let maxDialScale = max(7000.0, ceil(max(writeMBs, readMBs) / 1000.0) * 1000.0)
        let ratedTBW = viewModel.currentProjection.impliedRatedTBWBytes ?? viewModel.currentProjection.industryStandardTBWBytes
        let wearText = viewModel.benchmarkStressSize.wearImpactPercentText(ratedTBWBytes: ratedTBW)
        let preflightBlocker = viewModel.isBenchmarkRunning ? nil : viewModel.benchmarkPreflightBlocker
        let isStartBlocked = !viewModel.isBenchmarkRunning && preflightBlocker != nil

        return VStack(alignment: .leading, spacing: 18) {
            // CLEAN SPEEDOMETER INSTRUMENT CARD (Adapted to Apple Settings + Flame Orange Language)
            VStack(spacing: 14) {
                HStack(alignment: .center, spacing: 12) {
                    // Left Speedometer: WRITE (Flame Orange — illuminated exclusively during sequential write)
                    DiskSpeedometerGauge(
                        title: "WRITE",
                        valueMBps: writeMBs,
                        maxScaleMBps: maxDialScale,
                        random4KMBps: r4kWrite,
                        accent: theme.signalMint,
                        isActive: viewModel.benchmarkPhase == .writingSequential,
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
                                                : (isStartBlocked
                                                    ? [Color.secondary.opacity(0.38), Color.secondary.opacity(0.28)]
                                                    : [Color(red: 0.90, green: 0.28, blue: 0.11), Color(red: 0.97, green: 0.56, blue: 0.14)]),
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 96, height: 96)
                                    .overlay(
                                        Circle()
                                            .stroke(Color.white.opacity(viewModel.isBenchmarkRunning ? 0.80 : 0.0), lineWidth: 2.0)
                                            .padding(4)
                                            .animation(.easeInOut(duration: 0.22), value: viewModel.isBenchmarkRunning)
                                    )
                                    .shadow(
                                        color: isStartBlocked
                                            ? .clear
                                            : (viewModel.isBenchmarkRunning ? theme.brandAccent : theme.signalMint).opacity(0.32),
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
                                    } else if isStartBlocked {
                                        Image(systemName: "lock")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundColor(Color.white.opacity(0.90))
                                        Text("LOCKED")
                                            .font(.system(size: 11.5, weight: .bold))
                                            .tracking(0.6)
                                            .foregroundColor(Color.white.opacity(0.90))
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
                        .disabled(isStartBlocked)
                        .pointingHandCursor()

                        if viewModel.isBenchmarkRunning {
                            let prefix = viewModel.continuousBenchmarkLoop ? "Cycle \(max(1, viewModel.benchmarkLoopCycle)) · " : ""
                            Text("\(prefix)\(viewModel.benchmarkPhase.rawValue) · \(Int(viewModel.benchmarkProgress * 100))%")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(theme.signalMint)
                                .lineLimit(1)
                        }
                    }
                    .frame(width: 112)

                    // Right Speedometer: READ (System Blue — illuminates cleanly on WRITE -> READ handoff)
                    DiskSpeedometerGauge(
                        title: "READ",
                        valueMBps: readMBs,
                        maxScaleMBps: maxDialScale,
                        random4KMBps: r4kRead,
                        accent: theme.systemBlueAccent,
                        isActive: viewModel.benchmarkPhase == .readingSequential,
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
                    LiquidGlassToolbarGroup(isDark: theme.isDark, spacing: 6) {
                        ForEach(BenchmarkStressSize.allCases) { sz in
                            let active = viewModel.benchmarkStressSize == sz
                            let shortLabel = sz == .quick256MB ? "256 MB" : (sz == .standard1GB ? "1 GB" : "4 GB")
                            LiquidGlassPillButton(
                                title: shortLabel,
                                isPrimary: active,
                                isDisabled: viewModel.isBenchmarkRunning,
                                theme: theme
                            ) {
                                viewModel.benchmarkStressSize = sz
                            }
                        }
                    }
                    .frame(width: 248)
                }

                Divider().overlay(theme.hairline)

                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Continuous loop")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(theme.primaryText)
                        Text("Repeat WRITE → READ cycles until stopped (great for thermal throttle checks)")
                            .font(.system(size: 11))
                            .foregroundColor(theme.secondaryText)
                    }
                    Spacer()
                    LiquidGlassToggle(isOn: $viewModel.continuousBenchmarkLoop, theme: theme)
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

                if let blocker = preflightBlocker {
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 13))
                            .foregroundColor(theme.amberWarn)
                        Text(blocker)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(theme.primaryText)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        if viewModel.selectedDrive?.isInternal == false {
                            Button("Test Macintosh HD") {
                                viewModel.selectPrimaryInternalDrive()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(theme.amberWarn.opacity(theme.isDark ? 0.14 : 0.10))
                    )
                } else if let err = viewModel.benchmarkErrorMessage {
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
            // Full-Width Native macOS 26 Liquid Glass Action Pill Bar (Fallback on macOS 13–15)
            LiquidGlassToolbarGroup(isDark: theme.isDark, spacing: 8) {
                LiquidGlassPillButton(
                    title: "Log Snapshot",
                    icon: "camera",
                    isPrimary: true,
                    theme: theme
                ) {
                    viewModel.logManualSnapshot()
                }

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

            // Saved Wear Snapshots Grouped Card + Trend Sparklines
            let history = viewModel.historyForSelectedDrive.sorted { $0.capturedAt < $1.capturedAt }
            let tbwRaw: [UInt64] = history.compactMap(\.totalBytesWritten).filter { $0 > 0 }
            let tbwPoints: [Double] = tbwRaw.map { Double($0) }
            let tempRaw: [Int] = history.compactMap(\.temperatureCelsius).filter { $0 > 0 }
            let tempPoints: [Double] = tempRaw.map { Double($0) }

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Wear Snapshots")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("\(history.count) recorded")
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                }

                if tbwPoints.count >= 2 || tempPoints.count >= 2 {
                    HStack(spacing: 12) {
                        if tbwRaw.count >= 2, let firstTBW = tbwRaw.first, let lastTBW = tbwRaw.last {
                            snapshotTrendCard(
                                title: "Total Written Trend",
                                latestText: StorageFormatter.bytes(lastTBW, decimals: 2),
                                deltaText: lastTBW > firstTBW
                                    ? "+\(StorageFormatter.bytes(lastTBW - firstTBW, decimals: 1))"
                                    : "Stable",
                                values: tbwPoints,
                                accent: theme.signalMint,
                                theme: theme
                            )
                        }
                        if tempRaw.count >= 2, let lastTemp = tempRaw.last, let minTemp = tempRaw.min(), let maxTemp = tempRaw.max() {
                            snapshotTrendCard(
                                title: "Temperature Trend",
                                latestText: "\(lastTemp) °C",
                                deltaText: "Range \(minTemp)–\(maxTemp) °C",
                                values: tempPoints,
                                accent: theme.systemBlueAccent,
                                theme: theme
                            )
                        }
                    }
                }

                VStack(spacing: 0) {
                    if history.isEmpty {
                        Text("No wear snapshots logged yet. Click Log Snapshot above to start tracking trends.")
                            .font(.system(size: 12))
                            .foregroundColor(theme.secondaryText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 14)
                    } else {
                        ForEach(Array(history.reversed().enumerated()), id: \.element.id) { idx, snap in
                            HStack(spacing: 12) {
                                Text(Self.dateTimeFormatter.string(from: snap.capturedAt))
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundColor(theme.secondaryText)
                                Spacer()
                                Text(snap.overallHealthTier == .unknown ? "No S.M.A.R.T." : "Health \(snap.overallHealthRating)%")
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .foregroundColor(snap.overallHealthTier == .unknown ? theme.secondaryText : theme.tierColor(snap.overallHealthTier))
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

                            if idx < history.count - 1 {
                                Divider().overlay(theme.hairline)
                            }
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

    private func snapshotTrendCard(
        title: String,
        latestText: String,
        deltaText: String,
        values: [Double],
        accent: Color,
        theme: StudioTheme
    ) -> some View {
        let minVal = values.min() ?? 0
        let maxVal = values.max() ?? 1
        let span = max(0.0001, maxVal - minVal)

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(theme.secondaryText)
                Spacer()
                Text(deltaText)
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundColor(accent)
            }

            Text(latestText)
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundColor(theme.primaryText)

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let pts: [CGPoint] = values.enumerated().map { idx, val in
                    let x = values.count > 1 ? (w * CGFloat(idx) / CGFloat(values.count - 1)) : w
                    let norm = (maxVal == minVal) ? 0.5 : (val - minVal) / span
                    let y = h - 4 - (h - 8) * CGFloat(norm)
                    return CGPoint(x: x, y: y)
                }

                ZStack {
                    Path { path in
                        guard let first = pts.first, let last = pts.last else { return }
                        path.move(to: CGPoint(x: first.x, y: h))
                        for p in pts { path.addLine(to: p) }
                        path.addLine(to: CGPoint(x: last.x, y: h))
                        path.closeSubpath()
                    }
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(theme.isDark ? 0.28 : 0.20), accent.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )

                    Path { path in
                        guard let first = pts.first else { return }
                        path.move(to: first)
                        for p in pts.dropFirst() { path.addLine(to: p) }
                    }
                    .stroke(accent, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                    if let last = pts.last {
                        Circle()
                            .fill(accent)
                            .frame(width: 6, height: 6)
                            .position(last)
                    }
                }
            }
            .frame(height: 44)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(isDark: theme.isDark, cornerRadius: 11)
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
                    Text("\(writers.count) of your apps")
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                        .help("macOS only shares disk counters for apps running as you. System services (Spotlight, Time Machine, swap) are not included.")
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
