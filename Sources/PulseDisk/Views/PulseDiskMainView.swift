import AppKit
import Charts
import PulseDiskCore
import SwiftUI

struct PulseDiskMainView: View {
    @ObservedObject var viewModel: PulseDiskViewModel

    var body: some View {
        let theme = StudioTheme(isDark: viewModel.effectiveIsDark)

        HStack(spacing: 0) {
            // Pane 1: Clean Left Hardware & Workspace Sidebar (230pt)
            PulseDiskLeftRail(viewModel: viewModel, theme: theme)

            // Pane 2: Full-Width Precision Instrument Deck (Zero Right-Sidebar Clutter)
            VStack(spacing: 0) {
                topUtilityToolbar(theme: theme)
                mainDeckViewport(theme: theme)
            }
            .frame(minWidth: 790, maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
        .frame(minWidth: 1020, maxWidth: .infinity, minHeight: 660, maxHeight: .infinity)
        .preferredColorScheme(viewModel.effectiveColorScheme)
        .sheet(isPresented: $viewModel.isShowingSmartctlSheet) {
            SmartctlImportSheet(viewModel: viewModel, theme: theme)
        }
        .sheet(isPresented: $viewModel.isShowingSettingsSheet) {
            PulseDiskSettingsAndAboutSheet(viewModel: viewModel, theme: theme)
        }
    }

    // MARK: - Single Calm Top Utility Bar

    private func topUtilityToolbar(theme: StudioTheme) -> some View {
        ZStack {
            VisualEffectSurface(material: .headerView, blendingMode: .behindWindow)
            theme.headerTint

            HStack(spacing: 12) {
                if let drive = viewModel.selectedDrive {
                    HStack(spacing: 8) {
                        Image(systemName: viewModel.activeSection.icon)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(theme.systemBlueAccent)
                        Text(viewModel.activeSection.rawValue)
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(theme.primaryText)

                        Text("·")
                            .foregroundColor(theme.secondaryText)

                        Text("\(drive.model) (\(drive.bsdName))")
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundColor(theme.secondaryText)
                            .lineLimit(1)

                        HealthStatusPill(tier: drive.overallHealthTier, theme: theme)
                    }
                }

                Spacer(minLength: 8)

                // Compact Theme Picker
                HStack(spacing: 2) {
                    ForEach(AppThemeMode.allCases) { mode in
                        let active = (viewModel.preferences.themeMode == mode)
                        Button {
                            viewModel.preferences.themeMode = mode
                        } label: {
                            Image(systemName: mode.icon)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(active ? theme.primaryText : theme.secondaryText)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4.5)
                                .background(
                                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                                        .fill(active ? theme.activeSegmentFill : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("Theme: \(mode.menuTitle)")
                    }
                }
                .padding(2.5)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.subtleTrackFill))

                Button {
                    viewModel.copyHealthCardPNGToClipboard()
                } label: {
                    Label("Copy Card", systemImage: "doc.on.doc")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(RoundedRectangle(cornerRadius: 7.5, style: .continuous).fill(theme.subtleTrackFill))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Copy 2x Retina SSD Health Card PNG (serial redacted) — ⌘C")

                Button {
                    viewModel.exportDiagnosticReportToDisk()
                } label: {
                    Label("Export Report", systemImage: "square.and.arrow.up")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5.5)
                        .background(
                            RoundedRectangle(cornerRadius: 7.5, style: .continuous)
                                .fill(theme.systemBlueAccent)
                        )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("Export full Markdown S.M.A.R.T. & Lifespan report — ⌘E")
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 52)
        .overlay(alignment: .bottom) {
            Rectangle().fill(theme.hairline).frame(height: 1)
        }
    }

    // MARK: - Main Deck Viewport

    private func mainDeckViewport(theme: StudioTheme) -> some View {
        ZStack(alignment: .bottom) {
            theme.stageBase
                .ignoresSafeArea()

            if let drive = viewModel.selectedDrive {
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 16) {
                        if let rt = viewModel.runtime {
                            ForEach(rt.installationAdvisories.filter(\.isWarning)) { adv in
                                advisoryBanner(adv: adv, theme: theme)
                            }
                        }

                        switch viewModel.activeSection {
                        case .healthAndLifespan:
                            healthAndLifespanView(drive: drive, theme: theme)
                        case .speedBenchmark:
                            speedBenchmarkView(drive: drive, theme: theme)
                        case .smartTelemetry:
                            smartTelemetryView(drive: drive, theme: theme)
                        case .processActivity:
                            processAndSwapView(drive: drive, theme: theme)
                        }
                    }
                    .padding(20)
                }
            }

            if let toast = viewModel.statusToast {
                HStack(spacing: 7) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(theme.emeraldOk)
                    Text(toast)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .liquidGlass(isDark: theme.isDark)
                .padding(.bottom, 16)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private func advisoryBanner(adv: InstallationAdvisory, theme: StudioTheme) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.shield.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(theme.amberWarn)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text(adv.title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(theme.primaryText)
                Text(adv.explanation)
                    .font(.system(size: 11))
                    .foregroundColor(theme.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button("Install Guide") {
                viewModel.openSettings(tab: .forceInstallGuide)
            }
            .buttonStyle(.plain)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundColor(theme.systemBlueAccent)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(theme.systemBlueAccent.opacity(0.14)))
            .pointingHandCursor()
        }
        .padding(13)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.amberWarn.opacity(0.35), lineWidth: 1))
    }

    // MARK: - View 1: Health & Lifespan (Unified Flagship Summary)

    private func healthAndLifespanView(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let proj = viewModel.currentProjection
        let written = drive.totalBytesWritten ?? drive.bootBytesWritten
        let ratedTarget = proj.impliedRatedTBWBytes ?? proj.industryStandardTBWBytes
        let ceilingTarget = proj.enduranceCeilingTBWBytes
        let primaryYears = proj.ratedRemainingYears ?? proj.industryRemainingYears

        return VStack(alignment: .leading, spacing: 16) {
            // Drive Metadata Strip
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(theme.tierColor(drive.overallHealthTier).opacity(0.14))
                        .frame(width: 42, height: 42)
                    Image(systemName: drive.isInternal ? "internaldrive.fill" : "externaldrive.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(theme.tierColor(drive.overallHealthTier))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(drive.model)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Text("\(drive.volumeName) (/dev/\(drive.bsdName)) · Serial \(drive.redactedSerial(hideSerial: viewModel.preferences.hideSerialNumbers)) · FW \(drive.firmware.isEmpty ? "System" : drive.firmware) · \(drive.interconnect)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                        .lineLimit(1)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(drive.source.badgeTitle)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.systemBlueAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(theme.systemBlueAccent.opacity(0.13)))
                    Text(drive.completeness.displayTitle)
                        .font(.system(size: 10))
                        .foregroundColor(theme.secondaryText)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // 3 Primary Hero KPI Cards (Consistent Grid)
            HStack(spacing: 14) {
                CircularMetricGauge(
                    title: "Drive Health",
                    valueText: "\(drive.overallHealthRating)%",
                    subtitle: drive.overallHealthTier == .ok ? "Zero media or spare block faults" : drive.overallHealthTier.displayTitle,
                    progress: Double(drive.overallHealthRating) / 100.0,
                    accent: theme.tierColor(drive.overallHealthTier),
                    badge: drive.overallHealthTier.shortBadge,
                    theme: theme
                )

                CircularMetricGauge(
                    title: "Rated Endurance Left",
                    valueText: drive.ssdLifetimeLeftPercent.map { "\($0)%" } ?? "N/A",
                    subtitle: drive.temperatureCelsius.map { "\(StorageFormatter.bytes(written)) written · \($0) °C NAND" } ?? "\(StorageFormatter.bytes(written)) written",
                    progress: Double(drive.ssdLifetimeLeftPercent ?? 100) / 100.0,
                    accent: drive.lifetimeLevel == .good ? theme.emeraldOk : (drive.lifetimeLevel == .average ? theme.systemBlueAccent : theme.amberWarn),
                    badge: drive.lifetimeLevel.displayTitle,
                    theme: theme
                )

                CircularMetricGauge(
                    title: "Estimated Lifespan",
                    valueText: StorageFormatter.years(primaryYears),
                    subtitle: "At \(StorageFormatter.gbPerDay(fromBytesPerDay: proj.effectiveBytesPerDay)) (\(StorageFormatter.bytes(proj.annualProjectedWriteBytes))/yr)",
                    progress: min(1.0, primaryYears / 20.0),
                    accent: theme.systemBlueAccent,
                    badge: "HORIZON",
                    theme: theme
                )
            }

            // SSD Endurance Trajectory & Inline Calibration Card
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("SSD ENDURANCE & LIFESPAN TRAJECTORY")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.5)
                            .foregroundColor(theme.sectionHeaderText)
                        Text(proj.plainHeadline)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(theme.primaryText)
                    }

                    Spacer()

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            viewModel.showCalibrationControls.toggle()
                        }
                    } label: {
                        Label(viewModel.showCalibrationControls ? "Hide Calibration" : "Calibrate / What-If", systemImage: "slider.horizontal.3")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(theme.systemBlueAccent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(theme.systemBlueAccent.opacity(0.13)))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                enduranceBarRow(
                    label: "Manufacturer Rated Budget (\(StorageFormatter.bytes(ratedTarget, decimals: 0)))",
                    currentBytes: written,
                    targetBytes: ratedTarget,
                    color: theme.emeraldOk,
                    theme: theme
                )

                enduranceBarRow(
                    label: "Extended Flash Ceiling (\(StorageFormatter.bytes(ceilingTarget, decimals: 1)) · Est. \(StorageFormatter.years(proj.enduranceCeilingRemainingYears)) left)",
                    currentBytes: written,
                    targetBytes: ceilingTarget,
                    color: theme.systemBlueAccent,
                    theme: theme
                )

                // 3 Daily Write Rate Measurement Methods Side-by-Side
                HStack(spacing: 12) {
                    methodRateCard(
                        method: "Lifetime S.M.A.R.T. Avg",
                        rate: proj.lifetimeBytesPerDay.map { StorageFormatter.gbPerDay(fromBytesPerDay: $0) } ?? "Needs SMART TBW",
                        detail: "Total Written ÷ \(proj.activeDaysSourceLabel)",
                        theme: theme
                    )
                    methodRateCard(
                        method: "Current Boot Session",
                        rate: proj.bootSessionBytesPerDay.map { StorageFormatter.gbPerDay(fromBytesPerDay: $0) } ?? "N/A",
                        detail: "Boot Writes ÷ Uptime (\(viewModel.runtime?.formattedUptime ?? "live"))",
                        theme: theme
                    )
                    methodRateCard(
                        method: "Per-SSD Snapshot Delta",
                        rate: proj.snapshotTrendBytesPerDay.map { StorageFormatter.gbPerDay(fromBytesPerDay: $0) } ?? "Log 2+ snapshots",
                        detail: "Exact writes on THIS drive only (no external drive noise)",
                        theme: theme
                    )
                }

                if viewModel.showCalibrationControls {
                    Divider()
                    HStack(spacing: 18) {
                        VStack(alignment: .leading, spacing: 6) {
                            Toggle("Custom Mac Age (\(Int(viewModel.preferences.customOwnedDays)) days)", isOn: $viewModel.preferences.useCustomOwnedDays)
                                .font(.system(size: 11.5, weight: .semibold))
                            Slider(value: $viewModel.preferences.customOwnedDays, in: 14...2555, step: 15)
                                .disabled(!viewModel.preferences.useCustomOwnedDays)
                        }
                        .frame(maxWidth: .infinity)

                        VStack(alignment: .leading, spacing: 6) {
                            Toggle("What-If Daily Pace (\(Int(viewModel.preferences.scenarioWriteGBPerDay)) GB/day)", isOn: $viewModel.preferences.useScenarioWriteOverride)
                                .font(.system(size: 11.5, weight: .semibold))
                            Slider(value: $viewModel.preferences.scenarioWriteGBPerDay, in: 5...500, step: 5)
                                .disabled(!viewModel.preferences.useScenarioWriteOverride)
                        }
                        .frame(maxWidth: .infinity)

                        Button("Reset") {
                            viewModel.resetTrajectoryCalibration()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(10)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
                }
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // APFS Free Space Guard + Diagnostic Findings
            HStack(alignment: .top, spacing: 14) {
                apfsFreeSpaceCard(drive: drive, theme: theme)
                diagnosticSummaryCard(drive: drive, theme: theme)
            }

            // First-Party Practical SSD Guide
            firstPartyPurposeGuideCard(theme: theme)
        }
    }

    // MARK: - View 2: Blackmagic-Style Disk Read & Write Speed Benchmark

    private func speedBenchmarkView(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let ratedTBW = viewModel.currentProjection.impliedRatedTBWBytes ?? viewModel.currentProjection.industryStandardTBWBytes
        let wearText = viewModel.benchmarkStressSize.wearImpactPercentText(ratedTBWBytes: ratedTBW)
        let activeResult = viewModel.lastBenchmarkResult

        return VStack(alignment: .leading, spacing: 16) {
            // Control Header Card
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Disk Read & Write Speed Benchmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(theme.primaryText)
                    Text("Direct uncached file I/O (`F_NOCACHE`) measuring real physical NAND speed. Temporary file is auto-deleted immediately after test.")
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                }

                Spacer()

                Button {
                    viewModel.chooseBenchmarkFolder()
                } label: {
                    Label(viewModel.benchmarkTargetDisplayName, systemImage: "folder.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(theme.primaryText)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(theme.subtleTrackFill))
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isBenchmarkRunning)
                .pointingHandCursor()
                .help("Choose internal cache or any external SSD folder to benchmark")

                Picker("", selection: $viewModel.benchmarkStressSize) {
                    ForEach(BenchmarkStressSize.allCases) { size in
                        Text(size.displayTitle).tag(size)
                    }
                }
                .labelsHidden()
                .frame(width: 150)
                .disabled(viewModel.isBenchmarkRunning)

                Button {
                    if viewModel.isBenchmarkRunning {
                        viewModel.stopSpeedBenchmark()
                    } else {
                        viewModel.startSpeedBenchmark()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: viewModel.isBenchmarkRunning ? "stop.fill" : "play.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(viewModel.isBenchmarkRunning ? "STOP" : "START")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 7.5)
                    .background(
                        Capsule().fill(viewModel.isBenchmarkRunning ? theme.brandAccent : theme.emeraldOk)
                    )
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            if let err = viewModel.benchmarkErrorMessage {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(theme.brandAccent)
                    Text(err)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10).fill(theme.brandAccent.opacity(0.12)))
            }

            // Dual Blackmagic-Style Sweeping Speedometer Arcs
            HStack(spacing: 16) {
                SpeedometerArcCard(
                    title: "SEQUENTIAL WRITE",
                    speedMBps: viewModel.liveWriteMBps,
                    random4KMBps: viewModel.liveRandom4KWriteMBps,
                    maxScaleMBps: 7500,
                    accentGradient: [theme.emeraldOk, Color(red: 0.04, green: 0.72, blue: 0.96)],
                    isActivePhase: viewModel.benchmarkPhase == .writingSequential,
                    theme: theme
                )

                SpeedometerArcCard(
                    title: "SEQUENTIAL READ",
                    speedMBps: viewModel.liveReadMBps,
                    random4KMBps: viewModel.liveRandom4KReadMBps,
                    maxScaleMBps: 7500,
                    accentGradient: [Color(red: 0.04, green: 0.72, blue: 0.96), theme.systemBlueAccent],
                    isActivePhase: viewModel.benchmarkPhase == .readingSequential,
                    theme: theme
                )
            }

            // Status & Wear Safety Strip
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("PHASE: \(viewModel.benchmarkPhase.rawValue.uppercased())")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.primaryText)
                    Spacer()
                    Text("Estimated Wear Cost: \(wearText)")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundColor(theme.emeraldOk)
                    if let t = drive.temperatureCelsius {
                        Text("·  NAND Temp: \(t) °C")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(theme.secondaryText)
                    }
                }
                ProgressView(value: viewModel.benchmarkProgress)
                    .progressViewStyle(.linear)
                    .tint(theme.systemBlueAccent)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // Real-World Workload Readiness Matrix (Will It Work?)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("REAL-WORLD WORKLOAD READINESS")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(theme.sectionHeaderText)
                    Spacer()
                    if let res = activeResult, let t1 = res.startTempCelsius, let t2 = res.endTempCelsius {
                        Text("Thermal Delta: \(t1)°C → \(t2)°C")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(t2 >= 70 ? theme.amberWarn : theme.emeraldOk)
                    }
                }

                let matrix: [WorkloadReadinessItem] = activeResult?.workloadReadiness ?? [
                    WorkloadReadinessItem(id: "4k", title: "4K60 ProRes 422 HQ", requirement: "≥ 220 MB/s W/R", passed: false),
                    WorkloadReadinessItem(id: "8k", title: "8K RAW 60fps Video", requirement: "≥ 900 MB/s W/R", passed: false),
                    WorkloadReadinessItem(id: "xc", title: "Xcode & Docker Parallel", requirement: "≥ 1,500 MB/s R · ≥ 60 MB/s 4K", passed: false),
                    WorkloadReadinessItem(id: "llm", title: "70B Local LLM Weights", requirement: "≥ 2,500 MB/s Read", passed: false)
                ]

                HStack(spacing: 12) {
                    ForEach(matrix) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Image(systemName: activeResult == nil ? "circle.dashed" : (item.passed ? "checkmark.circle.fill" : "xmark.circle.fill"))
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(activeResult == nil ? theme.secondaryText : (item.passed ? theme.emeraldOk : theme.amberWarn))
                                Text(item.title)
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundColor(theme.primaryText)
                                    .lineLimit(1)
                            }
                            Text(item.requirement)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(theme.secondaryText)
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
                    }
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))

            // Recent Benchmark Runs
            if !viewModel.benchmarkHistory.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("RECENT BENCHMARK RUNS")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(theme.sectionHeaderText)

                    VStack(spacing: 1) {
                        ForEach(viewModel.benchmarkHistory) { run in
                            HStack {
                                Text(run.targetVolumeName)
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(theme.primaryText)
                                Text("(\(run.stressSizeMB) MB)")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundColor(theme.secondaryText)
                                Spacer()
                                Text(String(format: "Write: %.0f MB/s  ·  Read: %.0f MB/s  ·  4K: %.0f / %.0f MB/s", run.sequentialWriteMBps, run.sequentialReadMBps, run.random4KWriteMBps, run.random4KReadMBps))
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundColor(theme.systemBlueAccent)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8.5)
                            .background(theme.elevatedCardFill)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
                }
            }
        }
    }

    // MARK: - View 3: Inline-Expandable S.M.A.R.T. Telemetry Table

    private func smartTelemetryView(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Click any S.M.A.R.T. indicator below to expand its plain-English engineering explanation and recommended action.")
                .font(.system(size: 11.5))
                .foregroundColor(theme.secondaryText)

            ForEach(IndicatorCategory.allCases, id: \.rawValue) { cat in
                let group = drive.indicators.filter { $0.category == cat }
                if !group.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(cat.displayTitle.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.5)
                            .foregroundColor(theme.sectionHeaderText)

                        VStack(spacing: 1) {
                            ForEach(group) { ind in
                                let isExpanded = (viewModel.expandedIndicatorID == ind.id)
                                VStack(alignment: .leading, spacing: 0) {
                                    Button {
                                        withAnimation(.easeInOut(duration: 0.16)) {
                                            viewModel.expandedIndicatorID = isExpanded ? nil : ind.id
                                        }
                                    } label: {
                                        HStack(spacing: 12) {
                                            Circle()
                                                .fill(theme.tierColor(ind.status))
                                                .frame(width: 7.5, height: 7.5)

                                            VStack(alignment: .leading, spacing: 2) {
                                                HStack(spacing: 6) {
                                                    Text(ind.name)
                                                        .font(.system(size: 12.5, weight: .semibold))
                                                        .foregroundColor(theme.primaryText)
                                                    if ind.isPreFailCritical {
                                                        Text("PRE-FAIL")
                                                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                                            .foregroundColor(theme.brandAccent)
                                                            .padding(.horizontal, 5)
                                                            .padding(.vertical, 1.5)
                                                            .background(Capsule().fill(theme.brandAccent.opacity(0.14)))
                                                    }
                                                }
                                                if let delta = ind.deltaText {
                                                    Text(delta)
                                                        .font(.system(size: 10, weight: .medium))
                                                        .foregroundColor(theme.systemBlueAccent)
                                                }
                                            }

                                            Spacer()

                                            HStack(spacing: 6) {
                                                ZStack(alignment: .leading) {
                                                    Capsule().fill(theme.subtleTrackFill).frame(width: 76, height: 6)
                                                    Capsule()
                                                        .fill(theme.tierColor(ind.status))
                                                        .frame(width: max(6, 76 * CGFloat(ind.healthScore) / 100.0), height: 6)
                                                }
                                                Text("\(ind.healthScore)%")
                                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                                    .foregroundColor(theme.secondaryText)
                                                    .frame(width: 36, alignment: .trailing)
                                            }

                                            Text(ind.formattedValue)
                                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                                .foregroundColor(theme.primaryText)
                                                .frame(width: 240, alignment: .trailing)
                                                .lineLimit(1)

                                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                                .font(.system(size: 10, weight: .semibold))
                                                .foregroundColor(theme.secondaryText)
                                                .frame(width: 14)
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .pointingHandCursor()

                                    if isExpanded {
                                        VStack(alignment: .leading, spacing: 6) {
                                            Text(ind.plainExplanation)
                                                .font(.system(size: 11.5))
                                                .foregroundColor(theme.primaryText.opacity(0.9))
                                            if let note = ind.technicalNote {
                                                Text("Technical Note: \(note)")
                                                    .font(.system(size: 11))
                                                    .foregroundColor(theme.secondaryText)
                                            }
                                            Text("Guidance: \(ind.recommendation)")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundColor(theme.emeraldOk)
                                        }
                                        .padding(.horizontal, 32)
                                        .padding(.bottom, 12)
                                        .padding(.top, 2)
                                    }
                                }
                                .background(isExpanded ? theme.systemBlueAccent.opacity(theme.isDark ? 0.12 : 0.07) : theme.elevatedCardFill)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
                    }
                }
            }
        }
    }

    // MARK: - View 4: Process Disk Writers, Unified RAM Swap & Snapshot History

    private func processAndSwapView(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let history = viewModel.historyForSelectedDrive
        return VStack(alignment: .leading, spacing: 16) {
            if let rt = viewModel.runtime {
                HStack(spacing: 14) {
                    horizonCard(
                        badge: "APPLE SILICON & UPTIME",
                        title: rt.formattedUptime,
                        subtitle: "\(rt.chipBrand) (\(rt.cpuCoreCount)-core) · macOS \(rt.macOSVersion.isEmpty ? "arm64" : rt.macOSVersion)",
                        accent: theme.systemBlueAccent,
                        theme: theme
                    )
                    horizonCard(
                        badge: "UNIFIED RAM & SWAP",
                        title: StorageFormatter.bytes(rt.physicalRAMBytes, decimals: 0),
                        subtitle: "Swap Used: \(StorageFormatter.bytes(rt.swapUsedBytes)) of \(StorageFormatter.bytes(rt.swapTotalBytes))",
                        accent: rt.swapUsedBytes > 2_000_000_000 ? theme.amberWarn : theme.emeraldOk,
                        theme: theme
                    )
                    horizonCard(
                        badge: "ACTIVE PROCESS WRITES",
                        title: StorageFormatter.bytes(rt.sumProcessBytesWritten),
                        subtitle: "Cumulative bytes written by running user processes since launch",
                        accent: theme.brandAccent,
                        theme: theme
                    )
                }
            }

            // Top Running App Disk Writers
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("TOP RUNNING APP DISK WRITERS (SINCE LAUNCH)")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(theme.sectionHeaderText)
                    Spacer()
                    Text("Read-only via Darwin `proc_pid_rusage`")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }

                VStack(spacing: 1) {
                    ForEach(viewModel.topWriters.prefix(12)) { proc in
                        HStack(spacing: 10) {
                            Text(proc.processName)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(theme.primaryText)
                                .lineLimit(1)
                            Text("PID \(proc.pid)")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(theme.secondaryText)
                            Spacer()
                            Text("\(StorageFormatter.bytes(proc.bytesRead)) read")
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(theme.secondaryText)
                                .frame(width: 115, alignment: .trailing)
                            Text("\(StorageFormatter.bytes(proc.bytesWritten)) written")
                                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                .foregroundColor(theme.systemBlueAccent)
                                .frame(width: 135, alignment: .trailing)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8.5)
                        .background(theme.elevatedCardFill)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
            }

            // Historical Health Snapshots Chart
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("LOCAL S.M.A.R.T. SNAPSHOT HISTORY (\(history.count) RECORDED)")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundColor(theme.sectionHeaderText)
                    Spacer()
                    Button {
                        viewModel.logManualSnapshot()
                    } label: {
                        Label("Save Snapshot Now", systemImage: "plus.circle.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(theme.systemBlueAccent)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }

                if #available(macOS 13.0, *), history.count >= 2 {
                    Chart(history) { item in
                        LineMark(
                            x: .value("Time", item.capturedAt),
                            y: .value("Health %", item.overallHealthRating)
                        )
                        .foregroundStyle(theme.emeraldOk)
                        PointMark(
                            x: .value("Time", item.capturedAt),
                            y: .value("Health %", item.overallHealthRating)
                        )
                        .foregroundStyle(theme.emeraldOk)
                    }
                    .chartYScale(domain: 0...100)
                    .frame(height: 150)
                } else {
                    Text("Log snapshots over time (`⌘S`) to plot your drive's historical health curve and calculate exact per-SSD daily write trends.")
                        .font(.system(size: 11.5))
                        .foregroundColor(theme.secondaryText)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
        }
    }

    // MARK: - Supporting Cards

    private func apfsFreeSpaceCard(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        let usedRatio = drive.totalCapacityBytes > 0
            ? Double(drive.usedCapacityBytes) / Double(drive.totalCapacityBytes)
            : 0.3
        let lowSpace = drive.freeSpacePercent < viewModel.preferences.freeSpaceWarningPercent

        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("APFS FREE-SPACE GUARD")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.5)
                    .foregroundColor(theme.sectionHeaderText)
                Spacer()
                Text(String(format: "%.0f%% Free", drive.freeSpacePercent))
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(lowSpace ? theme.amberWarn : theme.emeraldOk)
            }

            Text("\(StorageFormatter.bytes(drive.availableCapacityBytes)) available of \(StorageFormatter.bytes(drive.totalCapacityBytes))")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(theme.primaryText)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.subtleTrackFill)
                    Capsule()
                        .fill(lowSpace ? theme.amberWarn : theme.systemBlueAccent)
                        .frame(width: max(8, geo.size.width * CGFloat(min(1.0, usedRatio))))
                }
            }
            .frame(height: 9)

            Text("Keeping at least 15% free space helps macOS and the NVMe controller wear-level cleanly without extra block erasures.")
                .font(.system(size: 10.5))
                .foregroundColor(theme.secondaryText)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
    }

    private func diagnosticSummaryCard(drive: DriveSnapshot, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DIAGNOSTIC FINDINGS")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.5)
                .foregroundColor(theme.sectionHeaderText)

            if drive.findings.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(theme.emeraldOk)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("All Monitored Checks Healthy")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(theme.primaryText)
                        Text("Wear budget, reserve spare blocks, media integrity, temperature, and free-space headroom are within safe operating margins.")
                            .font(.system(size: 11))
                            .foregroundColor(theme.secondaryText)
                    }
                }
            } else {
                ForEach(drive.findings.prefix(3)) { finding in
                    let color = theme.tierColor(finding.severity)
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: finding.severity == .unknown ? "info.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundColor(color)
                            .padding(.top, 2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(finding.title)
                                .font(.system(size: 11.5, weight: .bold))
                                .foregroundColor(theme.primaryText)
                            Text(finding.actionStep)
                                .font(.system(size: 10.5))
                                .foregroundColor(theme.secondaryText)
                        }
                    }
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
    }

    private func firstPartyPurposeGuideCard(theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("HOW PULSEDISK HELPS PROTECT YOUR SSD")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.5)
                .foregroundColor(theme.sectionHeaderText)

            HStack(alignment: .top, spacing: 14) {
                guideCol(
                    icon: "shield.checkered",
                    title: "Early Pre-Fail Warnings",
                    body: "Monitors critical NVMe safety flags, spare block depletion, and media integrity errors well before macOS Disk Utility reports failure.",
                    theme: theme
                )
                guideCol(
                    icon: "hourglass",
                    title: "Wear % vs. Capacity",
                    body: "Flash Wear % measures erase cycles against rated endurance — completely separate from how full your folders are.",
                    theme: theme
                )
                guideCol(
                    icon: "gauge.with.needle.fill",
                    title: "True Uncached Speed",
                    body: "Run the Speed Benchmark anytime to verify sustained Read/Write throughput (`F_NOCACHE`) and confirm your drive is not thermally throttling.",
                    theme: theme
                )
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
    }

    private func guideCol(icon: String, title: String, body: String, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundColor(theme.systemBlueAccent)
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(theme.primaryText)
            }
            Text(body)
                .font(.system(size: 11))
                .foregroundColor(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func horizonCard(badge: String, title: String, subtitle: String, accent: Color, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(badge)
                .font(.system(size: 9.5, weight: .bold))
                .tracking(0.4)
                .foregroundColor(accent)
            Text(title)
                .font(.system(size: 21, weight: .bold, design: .rounded))
                .foregroundColor(theme.primaryText)
            Text(subtitle)
                .font(.system(size: 10.5))
                .foregroundColor(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(theme.flatCardBorder, lineWidth: 1))
    }

    private func enduranceBarRow(label: String, currentBytes: UInt64, targetBytes: UInt64, color: Color, theme: StudioTheme) -> some View {
        let ratio = targetBytes > 0 ? min(1.0, Double(currentBytes) / Double(targetBytes)) : 0
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(label)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text(String(format: "%.2f%% consumed (%@ written)", ratio * 100.0, StorageFormatter.bytes(currentBytes)))
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundColor(theme.secondaryText)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(theme.subtleTrackFill)
                    Capsule()
                        .fill(color)
                        .frame(width: max(6, geo.size.width * CGFloat(ratio)))
                }
            }
            .frame(height: 8)
        }
    }

    private func methodRateCard(method: String, rate: String, detail: String, theme: StudioTheme) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(method)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(theme.secondaryText)
            Text(rate)
                .font(.system(size: 16.5, weight: .bold, design: .monospaced))
                .foregroundColor(theme.primaryText)
            Text(detail)
                .font(.system(size: 10))
                .foregroundColor(theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(theme.subtleTrackFill))
    }
}

// MARK: - Blackmagic-Style Sweeping Speedometer Arc Card

private struct SpeedometerArcCard: View {
    let title: String
    let speedMBps: Double
    let random4KMBps: Double
    let maxScaleMBps: Double
    let accentGradient: [Color]
    let isActivePhase: Bool
    let theme: StudioTheme

    var body: some View {
        let progress = max(0.0, min(1.0, speedMBps / maxScaleMBps))
        return VStack(spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.6)
                    .foregroundColor(theme.sectionHeaderText)
                Spacer()
                if isActivePhase {
                    HStack(spacing: 4) {
                        ProgressView().controlSize(.mini)
                        Text("TESTING")
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundColor(accentGradient.first ?? theme.emeraldOk)
                    }
                }
            }

            ZStack {
                // Background 240-degree track arc
                Circle()
                    .trim(from: 0.0, to: 0.68)
                    .stroke(theme.subtleTrackFill, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                    .rotationEffect(.degrees(147.5))

                // Active sweeping speed arc
                Circle()
                    .trim(from: 0.0, to: CGFloat(max(0.015, progress * 0.68)))
                    .stroke(
                        AngularGradient(colors: accentGradient, center: .center),
                        style: StrokeStyle(lineWidth: 14, lineCap: .round)
                    )
                    .rotationEffect(.degrees(147.5))
                    .animation(.easeOut(duration: 0.18), value: progress)

                VStack(spacing: 2) {
                    Text(speedMBps > 0 ? String(format: "%.0f", speedMBps) : "—")
                        .font(.system(size: 34, weight: .heavy, design: .monospaced))
                        .foregroundColor(theme.primaryText)
                    Text("MB/s")
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.secondaryText)
                }
                .offset(y: 6)
            }
            .frame(width: 196, height: 168)

            HStack {
                Text("4K Random:")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(theme.secondaryText)
                Text(random4KMBps > 0 ? String(format: "%.1f MB/s", random4KMBps) : "Pending")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.primaryText)
                Spacer()
                Text("Scale: \(Int(maxScaleMBps)) MB/s")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(theme.secondaryText)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.elevatedCardFill))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(isActivePhase ? (accentGradient.first ?? theme.emeraldOk).opacity(0.6) : theme.flatCardBorder, lineWidth: isActivePhase ? 1.5 : 1)
        )
    }
}

// MARK: - Sheet: Decode Pasted `smartctl -a` or JSON Output (`⌘I`)

private struct SmartctlImportSheet: View {
    @ObservedObject var viewModel: PulseDiskViewModel
    let theme: StudioTheme

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Decode `smartctl` Report (Plain Text or `--json=c`)")
                    .font(.system(size: 15, weight: .bold))
                Spacer()
                Button("Load Sample") {
                    viewModel.loadSampleSmartctlIntoSheet()
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Text("Paste the output of `smartctl -a /dev/disk0` or `smartctl --json=c -a /dev/disk0` from any Mac or server. Everything stays 100% offline on your Mac.")
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)

            TextEditor(text: $viewModel.pastedSmartctlText)
                .font(.system(size: 11.5, design: .monospaced))
                .frame(minHeight: 240)
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.secondary.opacity(0.25), lineWidth: 1))

            HStack {
                Button("Cancel") {
                    viewModel.isShowingSmartctlSheet = false
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Decode & Analyze") {
                    viewModel.decodePastedSmartctlReport()
                }
                .buttonStyle(.borderedProminent)
                .disabled(viewModel.pastedSmartctlText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 620, height: 400)
    }
}
